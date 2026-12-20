/// The board's writes with no line.
///
/// The board used to hide every verb when the line was gone. These are the
/// tests for the other behaviour: the write goes into this PC's queue in
/// order, the card shows it at once, and the server runs it once when the
/// line comes back.
///
/// The server here implements the contract the desktop's client half needs
/// from the real one - the five board mutations, the field merge on
/// `base_values`, and an operation id remembered so a repeat is answered
/// `duplicate` - and it misbehaves the way a network does: it can apply a
/// write and lose the answer on the way back. Which of those mutations the
/// live server declares today, and what it must add, is in
/// docs/offline-writes.md.
library;

import 'dart:io';

import 'package:gempire_sync/gempire_sync.dart';
import 'package:test/test.dart';

import 'support/sqlite_libs.dart';

class BoardServer implements SyncTransport {
  BoardServer() {
    rows['workflow']!['11'] = {
      'workflow_instance_id': 11,
      'project_id': 3,
      'monthly_plan_id': 5,
      'title': 'ريلز الشتاء',
      'content_text': '',
      'planned_date': '2026-12-22',
      'expected_output': 'ريلز 30 ثانية',
      'content_links': <String>[],
      'status': 'In Progress',
      'current_stage_instance_id': 101,
      'is_purged': false,
    };
    versions['workflow:11'] = 4;
    rows['stage']!['101'] = {
      'stage_instance_id': 101,
      'workflow_instance_id': 11,
      'stage_number': 1,
      'stage_name': 'تصميم',
      'stage_status': 'InProgress',
      'performer_user_id': 7,
    };
    versions['stage:101'] = 2;
    rows['stage']!['102'] = {
      'stage_instance_id': 102,
      'workflow_instance_id': 11,
      'stage_number': 2,
      'stage_name': 'كونتنت',
      'stage_status': 'Pending',
      'performer_user_id': null,
    };
    versions['stage:102'] = 1;
  }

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
  final Map<String, int> versions = {};
  final Set<String> seenOperations = {};

  /// How many times each operation id actually changed a row.
  final Map<String, int> applications = {};

  /// Every operation id the client sent, in order, repeats included.
  final List<String> received = [];

  bool online = true;

  /// Applies the write, then loses the answer on the way back.
  bool loseAnswerAfterApplying = false;

  /// The board mutations this server declares. The live server declares none
  /// of them today; the client half is what these tests prove.
  static const boardMutations = [
    MutationType(entityType: 'workflow', action: 'update'),
    MutationType(entityType: 'workflow', action: 'move'),
    MutationType(entityType: 'workflow', action: 'add_stage'),
    MutationType(entityType: 'workflow', action: 'return'),
    MutationType(entityType: 'stage', action: 'assign'),
    MutationType(entityType: 'stage', action: 'submit'),
  ];

  bool declaresBoard = true;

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
          if (declaresBoard) ...boardMutations,
        ],
      );

  @override
  Future<ChangePage> changes({required String entityType, String? cursor, int limit = 100}) async {
    if (!online) throw SyncCallException('offline');
    final all = <ChangeItem>[
      for (final entry in (rows[entityType] ?? {}).entries)
        ChangeItem(
          entityType: entityType,
          entityId: entry.key,
          version: versions['$entityType:${entry.key}'],
          updatedAt: '2026-12-20T00:00:00Z',
          changeKind: 'updated',
          data: Map<String, dynamic>.from(entry.value),
        ),
    ];
    return ChangePage(items: all, nextCursor: null);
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
      out.add(real);
    }
    return out;
  }

  MutationOutcome _apply(OutboxOp op) {
    if (seenOperations.contains(op.operationId)) {
      return MutationOutcome(operationId: op.operationId, status: 'duplicate');
    }
    final row = rows[op.entityType]?[op.entityId];
    if (row == null) {
      seenOperations.add(op.operationId);
      return MutationOutcome(
        operationId: op.operationId,
        status: 'rejected',
        error: {'code': 'not_found', 'message': 'Record not found.'},
      );
    }
    switch ('${op.entityType}.${op.action}') {
      case 'workflow.update':
      case 'stage.assign':
        return _merge(op, row);
      case 'workflow.move':
        return _move(op, row);
      case 'stage.submit':
        return _submit(op, row);
      case 'workflow.add_stage':
        return _addStage(op, row);
      case 'workflow.return':
        return _returnToWork(op, row);
      default:
        seenOperations.add(op.operationId);
        return MutationOutcome(
          operationId: op.operationId,
          status: 'rejected',
          error: {'code': 'unsupported', 'message': 'That write is not accepted here.'},
        );
    }
  }

  MutationOutcome _merge(OutboxOp op, Map<String, dynamic> row) {
    final changes = op.ownChanges;
    final base = ((op.payload['base_values'] as Map?) ?? const {}).cast<String, dynamic>();
    final conflicts = <String>[];
    final toApply = <String, dynamic>{};
    for (final entry in changes.entries) {
      final current = row[entry.key];
      if (current == entry.value) continue;
      if (!base.containsKey(entry.key) || current == base[entry.key]) {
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
        serverVersion: versions['${op.entityType}:${op.entityId}'],
        data: Map<String, dynamic>.from(row),
        error: {
          'code': 'version_conflict',
          'message': 'The record changed on the server.',
          'conflicting_fields': conflicts,
        },
      );
    }
    if (toApply.isNotEmpty) {
      row.addAll(toApply);
      versions['${op.entityType}:${op.entityId}'] = (versions['${op.entityType}:${op.entityId}'] ?? 1) + 1;
      applications[op.operationId] = (applications[op.operationId] ?? 0) + 1;
    }
    seenOperations.add(op.operationId);
    return MutationOutcome(
      operationId: op.operationId,
      status: 'applied',
      serverVersion: versions['${op.entityType}:${op.entityId}'],
      data: Map<String, dynamic>.from(row),
    );
  }

  /// A move is the one write whose target id the client cannot know in
  /// advance: the server owns which stage row the card lands on.
  MutationOutcome _move(OutboxOp op, Map<String, dynamic> post) {
    final body = op.actionBody ?? const {};
    final name = '${body['stage_name'] ?? ''}';
    Map<String, dynamic>? target;
    for (final row in rows['stage']!.values) {
      if (row['workflow_instance_id'] == post['workflow_instance_id'] && row['stage_name'] == name) {
        target = row;
      }
    }
    if (target == null) {
      seenOperations.add(op.operationId);
      return MutationOutcome(
        operationId: op.operationId,
        status: 'rejected',
        error: {'code': 'business_rule', 'message': 'That stage is not on this card.'},
      );
    }
    for (final row in rows['stage']!.values) {
      if (row['workflow_instance_id'] == post['workflow_instance_id'] &&
          row['stage_instance_id'] != target!['stage_instance_id'] &&
          row['stage_status'] == 'InProgress') {
        row['stage_status'] = 'Completed';
      }
    }
    target['stage_status'] = 'InProgress';
    post['current_stage_instance_id'] = target['stage_instance_id'];
    post['status'] = 'In Progress';
    versions['workflow:${post['workflow_instance_id']}'] =
        (versions['workflow:${post['workflow_instance_id']}'] ?? 1) + 1;
    applications[op.operationId] = (applications[op.operationId] ?? 0) + 1;
    seenOperations.add(op.operationId);
    return MutationOutcome(
      operationId: op.operationId,
      status: 'applied',
      serverVersion: versions['workflow:${post['workflow_instance_id']}'],
      data: Map<String, dynamic>.from(post),
    );
  }

  /// One stage back: the server owns which row that is, and it is the same
  /// shape of answer as a move.
  MutationOutcome _returnToWork(OutboxOp op, Map<String, dynamic> post) {
    Map<String, dynamic>? previous;
    for (final row in rows['stage']!.values) {
      if (row['workflow_instance_id'] != post['workflow_instance_id']) continue;
      if (previous == null || (row['stage_number'] as int) < (previous['stage_number'] as int)) {
        previous = row;
      }
    }
    if (previous == null) {
      seenOperations.add(op.operationId);
      return MutationOutcome(
        operationId: op.operationId,
        status: 'rejected',
        error: {'code': 'business_rule', 'message': 'There is no stage to go back to.'},
      );
    }
    previous['stage_status'] = 'InProgress';
    post['current_stage_instance_id'] = previous['stage_instance_id'];
    versions['workflow:${post['workflow_instance_id']}'] =
        (versions['workflow:${post['workflow_instance_id']}'] ?? 1) + 1;
    applications[op.operationId] = (applications[op.operationId] ?? 0) + 1;
    seenOperations.add(op.operationId);
    return MutationOutcome(
      operationId: op.operationId,
      status: 'applied',
      serverVersion: versions['workflow:${post['workflow_instance_id']}'],
      data: Map<String, dynamic>.from(post),
    );
  }

  MutationOutcome _submit(OutboxOp op, Map<String, dynamic> stage) {
    stage['stage_status'] = 'Completed';
    versions['stage:${op.entityId}'] = (versions['stage:${op.entityId}'] ?? 1) + 1;
    applications[op.operationId] = (applications[op.operationId] ?? 0) + 1;
    seenOperations.add(op.operationId);
    return MutationOutcome(
      operationId: op.operationId,
      status: 'applied',
      serverVersion: versions['stage:${op.entityId}'],
      data: Map<String, dynamic>.from(stage),
    );
  }

  MutationOutcome _addStage(OutboxOp op, Map<String, dynamic> post) {
    final body = op.actionBody ?? const {};
    final id = 200 + rows['stage']!.length;
    rows['stage']!['$id'] = {
      'stage_instance_id': id,
      'workflow_instance_id': post['workflow_instance_id'],
      'stage_number': body['stage_number'] ?? 1,
      'stage_name': body['stage_name'] ?? '',
      'stage_status': body['status'] ?? 'Assigned',
      'performer_user_id': body['performer_user_id'],
    };
    versions['stage:$id'] = 1;
    applications[op.operationId] = (applications[op.operationId] ?? 0) + 1;
    seenOperations.add(op.operationId);
    return MutationOutcome(
      operationId: op.operationId,
      status: 'applied',
      serverVersion: versions['workflow:${post['workflow_instance_id']}'],
      data: Map<String, dynamic>.from(post),
    );
  }

  @override
  Future<Map<String, dynamic>> post(String path, Map<String, dynamic> body) async {
    if (!online) throw SyncCallException('offline');
    return {'ok': true};
  }
}

void main() {
  setUpAll(() => useSqliteLibrary(plainSqliteLibrary));

  late Directory tmp;
  late LocalStore store;
  late BoardServer server;
  late SyncEngine engine;

  Future<void> open() async {
    store = LocalStore.openForAccount(directory: tmp.path, userId: 1);
    engine = SyncEngine(store: store, transport: server);
    await engine.pull();
  }

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('gempire-board-offline');
    server = BoardServer();
  });

  tearDown(() {
    try {
      store.close();
    } on Object {
      // already closed by a test
    }
    tmp.deleteSync(recursive: true);
  });

  PostRow post() => store.posts().firstWhere((p) => p.postId == 11);

  test('the server declaring the board mutations is what turns the queue on', () async {
    server.declaresBoard = false;
    await open();
    expect(engine.canQueue('workflow', 'update'), isFalse);
    expect(
      () => engine.queueWrite('workflow', '11', action: 'update', changes: {'title': 'x'}),
      throwsA(isA<StateError>()),
    );
    expect(store.queuedOps(), isEmpty);

    server.declaresBoard = true;
    await engine.capabilities(refresh: true);
    expect(engine.canQueue('workflow', 'update'), isTrue);
    expect(engine.canQueue('stage', 'submit'), isTrue);
  });

  test('a post save made with no line is on the card at once and lands once', () async {
    await open();
    server.online = false;

    final receipt = engine.queueWrite(
      'workflow',
      '11',
      action: 'update',
      changes: {'title': 'ريلز الشتاء - النسخة التانية', 'content_text': 'كابشن جديد'},
    );
    expect(receipt.queued, isTrue);
    // The card shows the person's own words before any line exists.
    expect(post().title, 'ريلز الشتاء - النسخة التانية');
    expect(post().contentText, 'كابشن جديد');
    expect(store.queuedOps(), hasLength(1));

    // The line comes back: the write is applied once and the queue empties.
    server.online = true;
    final report = await engine.push();
    expect(report.applied, 1);
    expect(server.applications[receipt.operationId], 1);
    expect(store.queuedOps(), isEmpty);
    expect(server.rows['workflow']!['11']!['title'], 'ريلز الشتاء - النسخة التانية');
    // And the card now shows the server's own copy, not an overlay.
    await engine.pull();
    expect(post().title, 'ريلز الشتاء - النسخة التانية');
    expect(store.overlayOps('workflow', '11'), isEmpty);
  });

  test('a stage hand-in queued with no line lands once and marks the stage done', () async {
    await open();
    server.online = false;

    final receipt = engine.queueWrite(
      'stage',
      '101',
      action: 'submit',
      body: const {'action': 'submit', 'comments': null},
      shown: const {'stage_status': 'Completed'},
    );
    expect(receipt.queued, isTrue);
    final shown = store.stages().firstWhere((s) => s.stageId == 101);
    expect(shown.status, 'Completed', reason: 'the card shows the stage handed in before the line');

    server.online = true;
    final report = await engine.push();
    expect(report.applied, 1);
    expect(server.applications[receipt.operationId], 1);
    expect(server.rows['stage']!['101']!['stage_status'], 'Completed');
    expect(store.queuedOps(), isEmpty);
  });

  test('a move queued with no line puts the card in the destination column', () async {
    await open();
    server.online = false;

    final receipt = engine.queueWrite(
      'workflow',
      '11',
      action: 'move',
      body: const {'stage_name': 'كونتنت', 'approve_current': true, 'stage_instance_id': 101},
      shown: const {'current_stage_instance_id': 102},
    );
    expect(receipt.queued, isTrue);
    expect(post().currentStageId, 102, reason: 'the card is drawn where the person sent it');

    server.online = true;
    await engine.push();
    expect(server.applications[receipt.operationId], 1);
    expect(server.rows['workflow']!['11']!['current_stage_instance_id'], 102);
    expect(server.rows['stage']!['101']!['stage_status'], 'Completed');
    expect(store.queuedOps(), isEmpty);
  });

  test('an assignment queued with no line names the person on the stage ahead', () async {
    await open();
    server.online = false;

    final receipt = engine.queueWrite(
      'stage',
      '102',
      action: 'assign',
      changes: const {'performer_user_id': 9},
      shown: const {'performer_user_id': 9, 'stage_status': 'Assigned'},
    );
    expect(receipt.queued, isTrue);

    server.online = true;
    await engine.push();
    expect(server.applications[receipt.operationId], 1);
    expect(server.rows['stage']!['102']!['performer_user_id'], 9);
    expect(store.queuedOps(), isEmpty);
  });

  test('a write whose answer is lost is not applied twice on the retry', () async {
    await open();
    server.online = false;
    final receipt = engine.queueWrite(
      'workflow',
      '11',
      action: 'update',
      changes: {'title': 'عنوان اتكتب من غير نت'},
    );
    server.online = true;

    // The server runs the write and the answer never arrives.
    server.loseAnswerAfterApplying = true;
    await engine.push();
    expect(server.applications[receipt.operationId], 1);
    expect(store.queuedOps(), hasLength(1), reason: 'nothing was confirmed, so it stays queued');

    // The retry is answered `duplicate`: the write ran once, and only once.
    server.loseAnswerAfterApplying = false;
    final second = await engine.push();
    expect(second.outcomes.single.status, 'duplicate');
    expect(server.applications[receipt.operationId], 1);
    expect(store.queuedOps(), isEmpty);

    // The pull after the push is what confirms the row and clears the overlay.
    await engine.pull();
    expect(post().title, 'عنوان اتكتب من غير نت');
    expect(store.overlayOps('workflow', '11'), isEmpty);
  });

  test('a return to work queued with no line lands once', () async {
    await open();
    // The card is on its second stage, so there is somewhere to go back to.
    server.rows['workflow']!['11']!['current_stage_instance_id'] = 102;
    server.rows['stage']!['102']!['stage_status'] = 'InProgress';
    server.rows['stage']!['101']!['stage_status'] = 'Completed';
    await engine.pull();
    server.online = false;

    final receipt = engine.queueWrite(
      'workflow',
      '11',
      action: 'return',
      body: const <String, Object?>{},
    );
    expect(receipt.queued, isTrue);

    server.online = true;
    await engine.push();
    expect(server.applications[receipt.operationId], 1);
    expect(server.rows['workflow']!['11']!['current_stage_instance_id'], 101);
    expect(store.queuedOps(), isEmpty);
  });

  test('the queue keeps its order across kinds of write', () async {
    await open();
    server.online = false;
    final save = engine.queueWrite('workflow', '11', action: 'update', changes: {'title': 'أ'});
    final move = engine.queueWrite(
      'workflow',
      '11',
      action: 'move',
      body: const {'stage_name': 'كونتنت', 'approve_current': true},
      shown: const {'current_stage_instance_id': 102},
    );
    final submit = engine.queueWrite('stage', '102', action: 'submit', body: const {'action': 'submit'});

    final queued = store.queuedOps().map((op) => op.operationId).toList();
    expect(queued, [save.operationId, move.operationId, submit.operationId]);

    server.online = true;
    await engine.push();
    expect(server.received, [save.operationId, move.operationId, submit.operationId]);
    expect(store.queuedOps(), isEmpty);
  });
}
