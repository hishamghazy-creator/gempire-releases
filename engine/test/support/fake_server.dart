/// A fake server for the hardening tests.
///
/// It behaves the way the ERP's sync endpoints are documented to behave:
/// field-level three-way merge on `base_values`, operation ids remembered so a
/// repeat is answered `duplicate`, and visibility scoped per person. On top of
/// that it can misbehave in the specific ways a real network does, so a test
/// can prove what the client does when an answer is lost, when an answer is
/// about a different operation, and when a cursor does not move.
///
/// It also carries the board's six mutations (`workflow.update`,
/// `workflow.move`, `workflow.add_stage`, `workflow.return`, `stage.assign`,
/// `stage.submit`), so
/// the writes the desktop queues with no line have a server to be replayed
/// against. Each one runs through the same handler its direct route runs:
/// `post('/production-board/posts/11/move', ...)` and a queued `move` end in
/// `_movePost`, not in two copies of the rule. The contract they implement,
/// and what the real backend still has to add, is `docs/sync-mutations.md`.
library;

import 'package:gempire_sync/gempire_sync.dart';

class FakeServer implements SyncTransport {
  FakeServer({
    List<Map<String, dynamic>>? tasks,
    this.pageSize = 100,
    List<String>? stageTemplate,
    List<Map<String, dynamic>>? workflows,
    List<Map<String, dynamic>>? stages,
  }) {
    template.addAll(stageTemplate ?? defaultStageTemplate);
    for (final task in tasks ?? defaultTasks) {
      rows['task']![('${task['task_id']}')] = Map<String, dynamic>.from(task);
      versions['${task['task_id']}'] = 1;
      visible.add('${task['task_id']}');
    }
    for (final post in workflows ?? const <Map<String, dynamic>>[]) {
      _seed('workflow', '${post['workflow_instance_id']}', post);
    }
    for (final stage in stages ?? const <Map<String, dynamic>>[]) {
      _seed('stage', '${stage['stage_instance_id']}', stage);
    }
  }

  static final defaultTasks = [
    {'task_id': 1, 'title': 'Script', 'description': '30s winter script', 'status': 'Task'},
    {'task_id': 2, 'title': 'Carousel', 'description': 'five product shots', 'status': 'Task'},
  ];

  /// The board's columns, in order, as the template carries them. A card only
  /// moves forward through these; Review takes no person, and a media post may
  /// skip Design on its way to it.
  static const defaultStageTemplate = [
    'كونتنت',
    'ميديا برودكشن',
    'تصميم',
    'مراجعة',
    'جاهز للنشر',
    'تم النشر',
  ];

  /// The six mutations the desktop queues with no line, each of which the real
  /// server has to declare in `GET /sync/capabilities` before the client will
  /// queue it. Delete is deliberately not one of them: a delete replayed hours
  /// later can land on a card somebody else has moved on, and nothing the
  /// server can check makes that safe.
  static const boardMutations = [
    MutationType(entityType: 'workflow', action: 'update'),
    MutationType(entityType: 'workflow', action: 'move'),
    MutationType(entityType: 'workflow', action: 'add_stage'),
    MutationType(entityType: 'workflow', action: 'return'),
    MutationType(entityType: 'stage', action: 'assign'),
    MutationType(entityType: 'stage', action: 'submit'),
  ];

  static const _boardVerbs = {
    'workflow.update',
    'workflow.move',
    'workflow.add_stage',
    'workflow.return',
    'stage.assign',
    'stage.submit',
  };

  /// The fields `PATCH /workflows/{id}` may set: the post's own words. Nothing
  /// else on the row is writable through this route.
  static const writablePostFields = {
    'title',
    'content_text',
    'planned_date',
    'expected_output',
    'content_links',
  };

  /// The one field `PATCH /workflow-stage-instances/{id}` may set. A stage's
  /// status moves through `act`, never through an assignment.
  static const writableStageFields = {'performer_user_id'};

  final Map<String, Map<String, Map<String, dynamic>>> rows = {
    'employee': {},
    'client': {},
    'service': {},
    'project': {},
    'monthly_plan': {},
    'workflow': {},
    'stage': {},
    'task': {},
    'notification': {},
  };

  /// Task and notification versions, keyed by the row's id, exactly as they
  /// always were: the existing tests set these by hand to stand in for another
  /// writer.
  final Map<String, int> versions = {};

  /// Board row versions, keyed `type:id` because a workflow id and a stage id
  /// can be the same number.
  final Map<String, int> boardVersions = {};

  final Set<String> visible = {};
  final Set<String> seenOperations = {};

  /// How many times each operation id actually changed a row. A replay must
  /// never push this above one.
  final Map<String, int> applications = {};

  /// Every operation id the client sent, in order, including repeats.
  final List<String> received = [];

  /// The board's columns, in order.
  final List<String> template = [];

  bool online = true;

  /// Whether the server declares the five board mutations. The live server
  /// declares none of them today; a test turns this off to prove the client
  /// refuses to queue a verb the server has not offered.
  bool declaresBoardMutations = true;

  /// Pages to hand out per `changes` call. Below the row count this makes the
  /// client page, which is what exercises the cursor.
  int pageSize;

  /// When true, `changes` always offers the same next cursor, so a client that
  /// follows a cursor without checking it moves would loop forever.
  bool stuckCursor = false;

  /// When true, the write is applied and then the answer is lost on the way
  /// back, the way a dropped connection looks to the client.
  bool loseAnswerAfterApplying = false;

  /// Rewrites the answer the client gets, so a test can hand it a `duplicate`
  /// with no row in it, an answer about a different operation, or no answer at
  /// all (returning null drops it from the response).
  MutationOutcome? Function(OutboxOp op, MutationOutcome real)? rewriteOutcome;

  int changesCalls = 0;

  void _seed(String entityType, String entityId, Map<String, dynamic> row) {
    rows[entityType]![entityId] = Map<String, dynamic>.from(row);
    boardVersions['$entityType:$entityId'] = (row['version'] as int?) ?? 1;
  }

  @override
  Future<bool> ping() async => online;

  @override
  Future<Capabilities> capabilities() async => Capabilities(
        protocolVersion: 2,
        pullTypes: const [
          'employee',
          'client',
          'service',
          'project',
          'monthly_plan',
          'workflow',
          'stage',
          'task',
          'notification',
        ],
        mutations: [
          const MutationType(entityType: 'task', action: 'update'),
          const MutationType(entityType: 'task', action: 'transition'),
          const MutationType(entityType: 'notification', action: 'read'),
          const MutationType(entityType: 'task_comment', action: 'create'),
          if (declaresBoardMutations) ...boardMutations,
        ],
      );

  @override
  Future<ChangePage> changes({required String entityType, String? cursor, int limit = 100}) async {
    if (!online) throw SyncCallException('offline');
    changesCalls++;
    final all = <ChangeItem>[];
    for (final entry in (rows[entityType] ?? {}).entries) {
      if (entityType == 'task' && !visible.contains(entry.key)) continue;
      all.add(ChangeItem(
        entityType: entityType,
        entityId: entry.key,
        version: _versionFor(entityType, entry.key),
        updatedAt: DateTime.now().toUtc().toIso8601String(),
        changeKind: 'updated',
        data: Map<String, dynamic>.from(entry.value),
      ));
    }
    var start = int.tryParse(cursor ?? '') ?? 0;
    if (start > all.length) start = all.length;
    final end = (start + pageSize) < all.length ? start + pageSize : all.length;
    final page = all.sublist(start, end);
    if (stuckCursor) {
      return ChangePage(items: page, nextCursor: '$start');
    }
    return ChangePage(items: page, nextCursor: end < all.length ? '$end' : null);
  }

  @override
  Future<List<MutationOutcome>> mutate(List<OutboxOp> ops) async {
    final out = <MutationOutcome>[];
    for (final op in ops) {
      received.add(op.operationId);
      final real = _apply(op);
      if (loseAnswerAfterApplying) {
        throw SyncCallException('connection closed while the answer was on its way');
      }
      final answer = rewriteOutcome == null ? real : rewriteOutcome!(op, real);
      if (answer != null) out.add(answer);
    }
    return out;
  }

  MutationOutcome _apply(OutboxOp op) {
    if (seenOperations.contains(op.operationId)) {
      return MutationOutcome(operationId: op.operationId, status: 'duplicate');
    }
    final verb = '${op.entityType}.${op.action}';
    if (_boardVerbs.contains(verb)) return _board(op, verb);
    // A board record with any other verb is not a field merge: it is a write
    // this server does not have a handler for.
    if (op.entityType == 'workflow' || op.entityType == 'stage') {
      return _reject(op, 'unsupported', 'That write is not accepted here.');
    }
    final row = rows[op.entityType]?[op.entityId];
    if (row == null || (op.entityType == 'task' && !visible.contains(op.entityId))) {
      seenOperations.add(op.operationId);
      return MutationOutcome(
        operationId: op.operationId,
        status: 'rejected',
        error: {'code': 'not_found', 'message': 'Task not found.'},
      );
    }
    final changes = ((op.payload['changes'] as Map?) ?? const {}).cast<String, dynamic>();
    final base = ((op.payload['base_values'] as Map?) ?? const {}).cast<String, dynamic>();
    final conflicts = <String>[];
    final toApply = <String, dynamic>{};
    for (final entry in changes.entries) {
      final current = row[entry.key];
      if (current == entry.value) continue; // already there
      if (base.containsKey(entry.key) && current == base[entry.key]) {
        toApply[entry.key] = entry.value;
      } else {
        conflicts.add(entry.key);
      }
    }
    if (conflicts.isNotEmpty) {
      seenOperations.add(op.operationId);
      return MutationOutcome(
        operationId: op.operationId,
        status: 'conflict',
        serverVersion: versions[op.entityId],
        data: Map<String, dynamic>.from(row),
        error: {
          'code': 'version_conflict',
          'message': 'The record changed on the server.',
          'conflicting_fields': conflicts,
        },
      );
    }
    seenOperations.add(op.operationId);
    if (toApply.isEmpty) {
      return MutationOutcome(
        operationId: op.operationId,
        status: 'applied',
        serverVersion: versions[op.entityId],
        data: Map<String, dynamic>.from(row),
      );
    }
    row.addAll(toApply);
    versions[op.entityId] = (versions[op.entityId] ?? 1) + 1;
    applications[op.operationId] = (applications[op.operationId] ?? 0) + 1;
    return MutationOutcome(
      operationId: op.operationId,
      status: 'applied',
      serverVersion: versions[op.entityId],
      data: Map<String, dynamic>.from(row),
    );
  }

  // ---------------------------------------------------------------------
  // The board: five mutations, five routes, one handler each
  //
  // Every answer carries `data` (the post row for a workflow verb, the stage
  // row for a stage verb) and `server_version`, because the client lays the
  // person's remaining words over that row and treats it as the confirmation.
  // ---------------------------------------------------------------------

  MutationOutcome _board(OutboxOp op, String verb) {
    final row = rows[op.entityType]?[op.entityId];
    if (row == null) {
      return _reject(op, 'not_found', 'That record is not here any more.');
    }
    switch (verb) {
      case 'workflow.update':
        return _patchWorkflow(op, row);
      case 'workflow.move':
        return _movePost(op, row);
      case 'workflow.add_stage':
        return _addStage(op, row);
      case 'workflow.return':
        return _returnToWork(op, row);
      case 'stage.assign':
        return _patchStage(op, row);
      case 'stage.submit':
        return _actStage(op, row);
    }
    return _reject(op, 'unsupported', 'That write is not accepted here.');
  }

  /// `PATCH /workflows/{id}`: the post's own fields, merged three-way.
  MutationOutcome _patchWorkflow(OutboxOp op, Map<String, dynamic> post) {
    final unknown = op.ownChanges.keys.where((f) => !writablePostFields.contains(f)).toList();
    if (unknown.isNotEmpty) {
      return _reject(op, 'business_rule', 'That field cannot be set on a post: ${unknown.join(', ')}.');
    }
    return _mergeInto(op, post);
  }

  /// `PATCH /workflow-stage-instances/{id}`: the person on that stage.
  MutationOutcome _patchStage(OutboxOp op, Map<String, dynamic> stage) {
    final unknown = op.ownChanges.keys.where((f) => !writableStageFields.contains(f)).toList();
    if (unknown.isNotEmpty) {
      return _reject(
        op,
        'business_rule',
        'Only the person on a stage can be set here: ${unknown.join(', ')}.',
      );
    }
    return _mergeInto(op, stage);
  }

  /// `POST /production-board/posts/{id}/move`: the card goes forward, to a
  /// stage on this board, from the stage it actually stands on.
  MutationOutcome _movePost(OutboxOp op, Map<String, dynamic> post) {
    final body = ((op.payload['body'] as Map?) ?? const {}).cast<String, dynamic>();
    final name = '${body['stage_name'] ?? ''}'.trim();
    if (name.isEmpty) {
      return _reject(op, 'business_rule', 'A move has to name the stage it goes to.');
    }
    final here = _currentStage(post);
    if (here == null) {
      return _reject(op, 'business_rule', 'This card has no stage to move from.');
    }
    // The card can have moved while the write waited in the queue. The client
    // sends the stage it saw, and a different one means this move is about a
    // board that no longer exists.
    final seen = body['stage_instance_id'];
    if (seen != null && '${seen}' != '${here['stage_instance_id']}') {
      return _reject(op, 'business_rule', 'The card has moved since this change was made.');
    }
    final targetNumber = _stageNumber(name);
    if (targetNumber == null) {
      return _reject(op, 'business_rule', 'That stage is not on this board.');
    }
    final hereNumber = _int(here['stage_number']) ?? 0;
    if (targetNumber <= hereNumber) {
      return _reject(
        op,
        'business_rule',
        'A card only moves forward: "$name" is not ahead of the stage it stands on.',
      );
    }
    final target = _stageRowFor(post, name) ??
        _createStageRow(post, name, targetNumber, body['performer_user_id']);
    // The stage the card leaves is finished by the move (the client sends
    // approve_current for exactly this).
    for (final stage in _stagesOf(post)) {
      if (stage['stage_instance_id'] != target['stage_instance_id'] &&
          stage['stage_status'] == 'InProgress') {
        stage['stage_status'] = 'Completed';
      }
    }
    target['stage_status'] = 'InProgress';
    if (body['performer_user_id'] != null) {
      target['performer_user_id'] = body['performer_user_id'];
    }
    post['current_stage_instance_id'] = target['stage_instance_id'];
    post['status'] = 'In Progress';
    _bump('workflow', op.entityId);
    return _applied(op, post);
  }

  /// `POST /workflows/{id}/stages`: a stage row the card did not carry yet,
  /// with the person who takes it. It does not move the card.
  MutationOutcome _addStage(OutboxOp op, Map<String, dynamic> post) {
    final body = ((op.payload['body'] as Map?) ?? const {}).cast<String, dynamic>();
    final name = '${body['stage_name'] ?? ''}'.trim();
    if (name.isEmpty) {
      return _reject(op, 'business_rule', 'A stage has to have a name.');
    }
    if (_stageRowFor(post, name) != null) {
      return _reject(
        op,
        'business_rule',
        'This card already carries a "$name" stage; name the person on that one instead.',
      );
    }
    final number = _int(body['stage_number']) ?? _stageNumber(name) ?? 1;
    _createStageRow(
      post,
      name,
      number,
      body['performer_user_id'],
      status: '${body['status'] ?? 'Assigned'}',
    );
    _bump('workflow', op.entityId);
    return _applied(op, post);
  }

  /// `POST /production-board/posts/{id}/return-to`: the card goes back one
  /// stage, and the server owns which row that is. One stage, never two: a
  /// card on Design comes back to Media Production, not to Content.
  MutationOutcome _returnToWork(OutboxOp op, Map<String, dynamic> post) {
    final here = _currentStage(post);
    if (here == null) {
      return _reject(op, 'business_rule', 'This card has no stage to come back from.');
    }
    final hereNumber = _int(here['stage_number']) ?? 0;
    Map<String, dynamic>? previous;
    for (final stage in _stagesOf(post)) {
      final number = _int(stage['stage_number']) ?? 0;
      if (number >= hereNumber) continue;
      if (previous == null || number > (_int(previous['stage_number']) ?? 0)) {
        previous = stage;
      }
    }
    if (previous == null) {
      return _reject(op, 'business_rule', 'This card is already on its first stage.');
    }
    here['stage_status'] = 'Pending';
    previous['stage_status'] = 'InProgress';
    post['current_stage_instance_id'] = previous['stage_instance_id'];
    post['status'] = 'In Progress';
    _bump('workflow', op.entityId);
    return _applied(op, post);
  }

  /// `POST /production-board/stages/{id}/act`: the person on the stage hands
  /// it in. Only the stage the card actually stands on can be handed in.
  MutationOutcome _actStage(OutboxOp op, Map<String, dynamic> stage) {
    final body = ((op.payload['body'] as Map?) ?? const {}).cast<String, dynamic>();
    if ('${body['action'] ?? ''}'.trim() != 'submit') {
      return _reject(op, 'business_rule', 'That is not something a stage does.');
    }
    final post = _postOf(stage);
    if (post == null) {
      return _reject(op, 'not_found', 'The card this stage belongs to is not here.');
    }
    if ('${stage['stage_status']}' == 'Completed') {
      return _reject(op, 'business_rule', 'That stage has already been handed in.');
    }
    final here = _currentStage(post);
    if (here == null || '${here['stage_instance_id']}' != op.entityId) {
      return _reject(op, 'business_rule', 'This card is not standing on that stage any more.');
    }
    stage['stage_status'] = 'Completed';
    _bump('stage', op.entityId);
    return _applied(op, stage);
  }

  /// The three-way merge both PATCH handlers run: a field the person changed
  /// and nobody else did lands; a field someone else changed since
  /// `base_values` is a conflict, named field by field.
  MutationOutcome _mergeInto(OutboxOp op, Map<String, dynamic> row) {
    final base = ((op.payload['base_values'] as Map?) ?? const {}).cast<String, dynamic>();
    final conflicts = <String>[];
    final toApply = <String, dynamic>{};
    for (final entry in op.ownChanges.entries) {
      final current = row[entry.key];
      if (current == entry.value) continue; // already there
      if (!base.containsKey(entry.key) || current == base[entry.key]) {
        toApply[entry.key] = entry.value;
      } else {
        conflicts.add(entry.key);
      }
    }
    if (conflicts.isNotEmpty) return _conflict(op, row, conflicts);
    if (toApply.isEmpty) return _unchanged(op, row);
    row.addAll(toApply);
    _bump(op.entityType, op.entityId);
    return _applied(op, row);
  }

  MutationOutcome _applied(OutboxOp op, Map<String, dynamic> row) {
    seenOperations.add(op.operationId);
    applications[op.operationId] = (applications[op.operationId] ?? 0) + 1;
    return MutationOutcome(
      operationId: op.operationId,
      status: 'applied',
      serverVersion: _versionFor(op.entityType, op.entityId),
      data: Map<String, dynamic>.from(row),
    );
  }

  /// The person's copy already said this: nothing changed, so nothing counts
  /// as an application.
  MutationOutcome _unchanged(OutboxOp op, Map<String, dynamic> row) {
    seenOperations.add(op.operationId);
    return MutationOutcome(
      operationId: op.operationId,
      status: 'applied',
      serverVersion: _versionFor(op.entityType, op.entityId),
      data: Map<String, dynamic>.from(row),
    );
  }

  MutationOutcome _conflict(OutboxOp op, Map<String, dynamic> row, List<String> fields) {
    seenOperations.add(op.operationId);
    return MutationOutcome(
      operationId: op.operationId,
      status: 'conflict',
      serverVersion: _versionFor(op.entityType, op.entityId),
      data: Map<String, dynamic>.from(row),
      error: {
        'code': 'version_conflict',
        'message': 'The record changed on the server.',
        'conflicting_fields': fields,
      },
    );
  }

  MutationOutcome _reject(OutboxOp op, String code, String message) {
    seenOperations.add(op.operationId);
    return MutationOutcome(
      operationId: op.operationId,
      status: 'rejected',
      error: {'code': code, 'message': message},
    );
  }

  /// The stage the card actually stands on: the row the post points at, and
  /// only if that names nothing, the first stage not finished.
  Map<String, dynamic>? _currentStage(Map<String, dynamic> post) {
    final stages = _stagesOf(post);
    if (stages.isEmpty) return null;
    stages.sort((a, b) => (_int(a['stage_number']) ?? 0).compareTo(_int(b['stage_number']) ?? 0));
    final named = '${post['current_stage_instance_id'] ?? ''}';
    for (final stage in stages) {
      if ('${stage['stage_instance_id']}' == named) return stage;
    }
    for (final stage in stages) {
      if ('${stage['stage_status']}' != 'Completed') return stage;
    }
    return stages.last;
  }

  List<Map<String, dynamic>> _stagesOf(Map<String, dynamic> post) => [
        for (final stage in rows['stage']!.values)
          if ('${stage['workflow_instance_id']}' == '${post['workflow_instance_id']}') stage,
      ];

  Map<String, dynamic>? _stageRowFor(Map<String, dynamic> post, String name) {
    for (final stage in _stagesOf(post)) {
      if ('${stage['stage_name']}'.trim() == name) return stage;
    }
    return null;
  }

  Map<String, dynamic>? _postOf(Map<String, dynamic> stage) {
    final id = '${stage['workflow_instance_id']}';
    return rows['workflow']![id];
  }

  int? _stageNumber(String name) {
    final index = template.indexOf(name);
    return index < 0 ? null : index + 1;
  }

  /// A stage row the server allocates the id for: this is the one thing the
  /// client cannot know in advance, which is why a queued move to a stage the
  /// card does not carry keeps its column until the answer arrives.
  Map<String, dynamic> _createStageRow(
    Map<String, dynamic> post,
    String name,
    int number,
    Object? performerUserId, {
    String status = 'Pending',
  }) {
    var next = 0;
    for (final id in rows['stage']!.keys) {
      final value = int.tryParse(id) ?? 0;
      if (value > next) next = value;
    }
    final row = <String, dynamic>{
      'stage_instance_id': next + 1,
      'workflow_instance_id': post['workflow_instance_id'],
      'stage_number': number,
      'stage_name': name,
      'stage_status': performerUserId == null ? status : 'Assigned',
      'performer_user_id': performerUserId,
    };
    _seed('stage', '${next + 1}', row);
    return rows['stage']!['${next + 1}']!;
  }

  int? _int(Object? value) => value is num ? value.toInt() : int.tryParse('$value');

  int? _versionFor(String entityType, String entityId) {
    if (entityType == 'workflow' || entityType == 'stage') {
      return boardVersions['$entityType:$entityId'];
    }
    return versions[entityId];
  }

  void _bump(String entityType, String entityId) {
    if (entityType == 'workflow' || entityType == 'stage') {
      final key = '$entityType:$entityId';
      boardVersions[key] = (boardVersions[key] ?? 1) + 1;
      return;
    }
    versions[entityId] = (versions[entityId] ?? 1) + 1;
  }

  /// The version the server holds for one row, for a test that wants to see it.
  int? versionOf(String entityType, String entityId) => _versionFor(entityType, entityId);

  @override
  Future<Map<String, dynamic>> post(String path, Map<String, dynamic> body) async {
    if (!online) throw SyncCallException('offline');
    directCalls.add('$path $body');
    // The three POST routes run the handler the queued mutation runs. A
    // queued write and a direct one therefore cannot drift apart.
    final move = RegExp(r'^/production-board/posts/([^/]+)/move$').firstMatch(path);
    if (move != null) return _runRoute('workflow', 'move', move.group(1)!, body);
    final add = RegExp(r'^/workflows/([^/]+)/stages$').firstMatch(path);
    if (add != null) return _runRoute('workflow', 'add_stage', add.group(1)!, body);
    final back = RegExp(r'^/production-board/posts/([^/]+)/return-to$').firstMatch(path);
    if (back != null) return _runRoute('workflow', 'return', back.group(1)!, body);
    final act = RegExp(r'^/production-board/stages/([^/]+)/act$').firstMatch(path);
    if (act != null) return _runRoute('stage', 'submit', act.group(1)!, body);
    return {'ok': true};
  }

  /// Runs one direct call through the mutation handler and answers the way the
  /// route answers: the row, or a refusal the caller must see.
  Map<String, dynamic> _runRoute(
    String entityType,
    String action,
    String entityId,
    Map<String, dynamic> body,
  ) {
    routeCalls++;
    final outcome = _apply(OutboxOp(
      operationId: 'route-$routeCalls',
      entityType: entityType,
      entityId: entityId,
      action: action,
      payload: {'changes': const <String, dynamic>{}, 'base_values': const <String, dynamic>{}, 'body': body},
      baseVersion: null,
      state: 'pending',
      attempts: 0,
      createdAt: '',
    ));
    if (outcome.status != 'applied' && outcome.status != 'duplicate') {
      throw SyncCallException(outcome.message);
    }
    return {'status': outcome.status, 'data': outcome.data};
  }

  int routeCalls = 0;

  final List<String> directCalls = [];

  void serverSideEdit(String id, Map<String, dynamic> changes) {
    rows['task']![id]!.addAll(changes);
    versions[id] = (versions[id] ?? 1) + 1;
  }
}
