/// Account-bound adapter for the Production Board. The sync mirror supplies
/// posts, not tasks. The signed-in board read can supply additional facts but
/// never grants access to another project or another account.
library;

import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'package:gempire_sync/gempire_sync.dart';

import 'app_state.dart';
import 'board_posts.dart';
import 'page_api.dart';
import 'screens/board_data.dart';
import 'shell/scoped_projects.dart';

class MirrorBoardData extends BoardData {
  MirrorBoardData(this._app, {required bool arabic})
    : _arabic = arabic,
      _store = _app.store,
      _userId = _app.account?['user_id'],
      _origin = _app.server,
      _api = _app.pageApi {
    _app.addListener(_appChanged);
    _appChanged();
  }

  final AppState _app;
  final LocalStore? _store;
  final Object? _userId;
  final String? _origin;
  final PageApi? _api;
  bool _arabic;
  bool _disposed = false;
  bool _invalidated = false;
  bool _loaded = false;
  DateTime? _lastSync;
  String? _templateJson;
  int? _projectId;
  String? _monthId;
  int _request = 0;
  Map<String, dynamic>? _livePayload;
  List<BoardProject> _remoteProjects = const [];
  BoardViewState _viewState = BoardViewState.loading;
  bool _authRejected = false;
  bool _projectWithheld = false;

  @override
  BoardViewState get viewState =>
      _sameAccount ? _viewState : BoardViewState.unavailable;

  List<BoardProject> _projects = const [];
  List<BoardMonth> _months = const [];
  List<BoardStage> _stages = const [];
  List<BoardPost> _cards = const [];
  final Map<int, BoardCardDetails> _details = {};
  final Map<int, List<BoardPostStage>> _postStages = {};

  bool get _sameAccount =>
      !_disposed &&
      !_invalidated &&
      !_app.locked &&
      _store != null &&
      identical(_store, _app.store) &&
      _userId != null &&
      _userId == _app.account?['user_id'] &&
      _origin == _app.server &&
      identical(_api, _app.pageApi);

  @override
  List<BoardProject> get projects => _sameAccount ? _projects : const [];
  @override
  BoardProject? get activeProject =>
      projects.where((p) => p.id == _projectId).firstOrNull;
  @override
  List<BoardMonth> get months => _sameAccount ? _months : const [];
  @override
  BoardMonth? get activeMonth =>
      months.where((m) => m.id == _monthId).firstOrNull;
  @override
  List<BoardStage> get stages => _sameAccount ? _stages : const [];
  @override
  List<BoardPost> get cards => _sameAccount ? _cards : const [];
  @override
  BoardCardDetails? details(int postId) =>
      _sameAccount ? _details[postId] : null;

  @override
  List<BoardPostStage> stagesOf(int postId) =>
      _sameAccount ? (_postStages[postId] ?? const []) : const [];

  void setArabic(bool value) {
    if (!_sameAccount || value == _arabic) return;
    _arabic = value;
    _reload();
    notifyListeners();
  }

  @override
  void selectProject(int projectId) {
    if (!_sameAccount ||
        _authRejected ||
        _projectId == projectId ||
        !projects.any((p) => p.id == projectId)) {
      return;
    }
    _projectId = projectId;
    _projectWithheld = false;
    _viewState = BoardViewState.loading;
    _monthId = null;
    _livePayload = null;
    _request++;
    _reload();
    notifyListeners();
    unawaited(_refreshLive());
  }

  @override
  void selectMonth(String monthId) {
    if (!_sameAccount ||
        _authRejected ||
        _monthId == monthId ||
        !months.any((m) => m.id == monthId)) {
      return;
    }
    _monthId = monthId;
    _reload();
    notifyListeners();
  }

  void _appChanged() {
    if (!_sameAccount) {
      if (_disposed || _invalidated) return;
      _invalidated = true;
      _clear();
      notifyListeners();
      return;
    }
    final templateJson = _store!.meta('stage_template');
    final synced = !_loaded || _lastSync != _app.lastSync;
    if (!synced && templateJson == _templateJson) return;
    _loaded = true;
    _lastSync = _app.lastSync;
    _templateJson = templateJson;
    _reload();
    notifyListeners();
    if (synced && !_authRejected) unawaited(_refreshLive());
  }

  Future<void> _refreshLive() async {
    if (!_sameAccount || _authRejected) return;
    final api = _api;
    var request = ++_request;
    bool current() => _sameAccount && request == _request;
    if (api == null) {
      _viewState = BoardViewState.offline;
      notifyListeners();
      return;
    }
    try {
      if (_projectId == null) {
        final projects = await readScopedProjects(api);
        if (!current()) return;
        if (projects == null) {
          _viewState = BoardViewState.unavailable;
          notifyListeners();
          return;
        }
        _remoteProjects = [
          for (final project in projects)
            BoardProject(project.id, project.label),
        ];
        _reload();
        // _reload may select the first scoped project on initial mount.
        request = _request;
      }
      final project = _projectId;
      if (project == null) {
        _viewState = BoardViewState.ready;
        notifyListeners();
        return;
      }
      final result = await api.get(
        '/production-board',
        query: {'project_id': '$project'},
      );
      if (!current() || _projectId != project) return;
      final body = result.map;
      if (result.ok &&
          body != null &&
          body['posts'] is List &&
          body['plans'] is List &&
          body['stages'] is List &&
          body['template'] is List) {
        _livePayload = body;
        _projectWithheld = false;
        _viewState = BoardViewState.ready;
      } else {
        _livePayload = null;
        if (result.status == 403) {
          _projectWithheld = true;
          _viewState = BoardViewState.forbidden;
        } else if (result.kind == ApiResultKind.notFound ||
            result.kind == ApiResultKind.unauthorized ||
            result.kind == ApiResultKind.locked) {
          _projectWithheld = true;
          _authRejected = result.kind == ApiResultKind.unauthorized;
          _viewState = BoardViewState.unavailable;
        } else {
          _viewState = result.kind == ApiResultKind.offline
              ? BoardViewState.offline
              : BoardViewState.unavailable;
        }
      }
      _reload();
      notifyListeners();
    } catch (_) {
      if (!current()) return;
      _livePayload = null;
      _viewState = BoardViewState.unavailable;
      _reload();
      notifyListeners();
    }
  }

  void _clear() {
    _request++;
    _livePayload = null;
    _remoteProjects = const [];
    _projects = const [];
    _months = const [];
    _stages = const [];
    _cards = const [];
    _details.clear();
    _postStages.clear();
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _app.removeListener(_appChanged);
    _clear();
    super.dispose();
  }

  void _reload() {
    if (!_sameAccount) return;
    final store = _store!;
    var template = const <StageTemplateEntry>[];
    try {
      if (_templateJson != null) {
        template = stageTemplateFrom(jsonDecode(_templateJson!));
      }
    } on FormatException {
      // No local template: posts with unmatched pointers have no column.
    }
    _projects = _remoteProjects.isNotEmpty
        ? _remoteProjects
        : [
            for (final row in store.entitiesOfType('project'))
              if (_id(row['project_id']) case final id?)
                if (row['is_archived'] != true && row['archived_at'] == null)
                  BoardProject(id, '${row['name'] ?? row['title'] ?? ''}'),
          ];
    if (!_projects.any((p) => p.id == _projectId)) {
      _projectId = _projects.firstOrNull?.id;
      _monthId = null;
      _livePayload = null;
      _request++;
    }
    final project = _projectId;
    final live = _livePayload;
    if (live != null) template = stageTemplateFrom(live['template']);
    if (_projectWithheld || project == null) {
      _months = const [];
      _stages = const [];
      _cards = const [];
      _details.clear();
      _postStages.clear();
      return;
    }

    final planRows = live == null
        ? store.entitiesOfType('monthly_plan')
        : _rows(live['plans']);
    final plans = <int, ({String label, int period, int? year, int? month})>{};
    for (final row in planRows) {
      if (_id(row['project_id']) != project || row['is_archived'] == true) {
        continue;
      }
      final id = _id(row['plan_id']) ?? _id(row['monthly_plan_id']);
      if (id == null) continue;
      final year = _id(row['period_year']);
      final month = _id(row['period_month']);
      final label = _monthLabel(row);
      if (label.isNotEmpty) {
        plans[id] = (
          label: label,
          period: (year ?? 0) * 12 + (month ?? 0),
          year: year,
          month: month,
        );
      }
    }
    final sortedPlans = plans.entries.toList()
      ..sort((a, b) => b.value.period.compareTo(a.value.period));
    _months = [
      for (final entry in sortedPlans)
        BoardMonth(
          '${entry.key}',
          entry.value.label,
          year: entry.value.year,
          month: entry.value.month,
        ),
    ];
    if (!_months.any((m) => m.id == _monthId)) {
      _monthId = _months.firstOrNull?.id;
    }
    final month = int.tryParse(_monthId ?? '');
    final liveRows = _rows(live?['posts']);
    final purged = {
      for (final row in liveRows)
        if (row['is_purged'] == true || row['is_purged'] == 1)
          _id(row['workflow_instance_id']),
    };
    final mirror = postsFromMirror(store.posts())
        .where(
          (post) =>
              post.projectId == project &&
              !purged.contains(post.postId) &&
              (month == null || post.monthlyPlanId == month),
        )
        .toList();
    _cards = live == null
        ? mirror
        : mergeLive(
            mirror,
            {
              ...live,
              'posts': [
                for (final row in liveRows)
                  if (_id(row['project_id']) == project &&
                      !purged.contains(_id(row['workflow_instance_id'])))
                    row,
              ],
            },
            template: template,
            projectId: project,
            monthlyPlanId: month,
          );

    final actualColumns = {
      for (final post in _cards) post.postId: post.columnStageId,
    };
    final templateCounts = <int, int>{};
    for (final row in template) {
      templateCounts.update(
        row.templateStageId,
        (count) => count + 1,
        ifAbsent: () => 1,
      );
    }
    final instances = <int, Set<int>>{};
    final stageRows = live == null
        ? store.entitiesOfType('stage')
        : _rows(live['stages']);
    for (final stage in stageRows) {
      final postId = _id(stage['workflow_instance_id']);
      final instance = _id(stage['stage_instance_id']);
      if (instance == null || actualColumns[postId] != instance) continue;
      final templateId = _id(stage['template_stage_id']);
      // Join the post's stored stage instance to the server's template ID.
      // An absent or unknown relation belongs in No stage, never in a guessed column.
      if (templateId == null || templateCounts[templateId] != 1) continue;
      instances.putIfAbsent(templateId, () => {}).add(instance);
    }
    // The card's own stage rows, for the subtask list under the card. Kept
    // separate from `instances`, which only maps a column to the one instance
    // the card stands on: a post that skipped a stage has no row for it, and a
    // finished row above the card's column still belongs on the card.
    _postStages.clear();
    final cancelled = {'Cancelled'};
    for (final stage in stageRows) {
      final postId = _id(stage['workflow_instance_id']);
      final instance = _id(stage['stage_instance_id']);
      if (postId == null || instance == null) continue;
      final status = stage['status'];
      final stageStatus = stage['stage_status'];
      if (cancelled.contains(status) || cancelled.contains(stageStatus)) {
        continue;
      }
      final name = '${stage['stage_name'] ?? ''}'.trim();
      if (name.isEmpty) continue;
      _postStages.putIfAbsent(postId, () => []).add(
        BoardPostStage(
          stageInstanceId: instance,
          number: _id(stage['stage_number']) ?? 0,
          name: name,
          status: status is String ? status : null,
          stageStatus: stageStatus is String ? stageStatus : null,
        ),
      );
    }
    for (final rows in _postStages.values) {
      rows.sort((a, b) => a.number.compareTo(b.number));
    }

    final publishSteps = live == null
        ? _app.publishSteps
        : publishStepsFromRoles(template);
    _stages = [
      for (final row in template)
        BoardStage(
          id: row.templateStageId,
          label: !_arabic && row.nameEn.isNotEmpty ? row.nameEn : row.name,
          // Content is the named entry, not whichever stage happens to come first.
          isContent: row.name == 'كونتنت' || row.nameEn == 'Content',
          publishStep: publishSteps[row.templateStageId],
          stageInstanceIds: instances[row.templateStageId] ?? const {},
        ),
    ];
    _details.clear();
    for (final post in _cards) {
      _details[post.postId] = BoardCardDetails(
        projectLabel: activeProject?.name,
        monthLabel: plans[post.monthlyPlanId]?.label,
        // The lamp and the pill are two fields, as they are on the web: the
        // dot comes from here, the words stay the post's own status, which the
        // card already reads (`arStatus(post.status)`).
        signal: _signalOf(post),
      );
    }
  }

  static List<Map<String, dynamic>> _rows(Object? raw) => raw is List
      ? [
          for (final row in raw)
            if (row is Map<String, dynamic>) row,
        ]
      : const [];

  static int? _id(Object? value) => switch (value) {
    int n => n,
    String s => int.tryParse(s),
    _ => null,
  };

  static String _monthLabel(Map<String, dynamic> plan) {
    final label = plan['label'] ?? plan['name'] ?? plan['title'];
    if (label is String && label.trim().isNotEmpty) return label;
    final year = _id(plan['period_year']) ?? _id(plan['year']);
    final month = _id(plan['period_month']) ?? _id(plan['month']);
    return year != null && month != null
        ? '$year-${month.toString().padLeft(2, '0')}'
        : '';
  }

  // ---------------------------------------------------------------------
  // Assign and Move (2026-12-19)
  //
  // The board was read-only here: canAssign and canMove answered false, so the
  // card drew no buttons at all, and the two mutations behind them were stubs
  // that returned nothing or threw. Assign and Move are the card's two actions
  // on the web and on the phone, so they are wired here to the same routes
  // those two surfaces call, off the board payload this adapter already holds.
  //
  // Additive only: the read paths, the sync mirror and the drag rules are
  // untouched, and nothing here widens who may see a project. The server judges
  // every write again (a 403 is the server's answer, not this adapter's).
  //
  // Creation, content and delete stay off: the card has no such control yet,
  // and a verb invented here would be a second place to get the rules wrong.
  // ---------------------------------------------------------------------

  List<Map<String, dynamic>> get _templateRows {
    final rows = _livePayload?['template'];
    if (rows is! List) return const [];
    return [
      for (final row in rows)
        if (row is Map) Map<String, dynamic>.from(row),
    ];
  }

  List<Map<String, dynamic>> get _stageRows {
    final rows = _livePayload?['stages'];
    if (rows is List) {
      return [
        for (final row in rows)
          if (row is Map) Map<String, dynamic>.from(row),
      ];
    }
    // No line: the stage rows the sync mirror holds, in the same shape, so a
    // card still knows which stage it stands on and a queued hand-in has
    // something to name.
    final store = _store;
    if (store == null) return const [];
    return [
      for (final row in store.stages())
        {
          'stage_instance_id': row.stageId,
          'workflow_instance_id': row.workflowId,
          'stage_number': row.number,
          'stage_name': row.name,
          'stage_status': row.status,
        },
    ];
  }

  static int? _rowInt(Object? value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value);
    return null;
  }

  static String _label(Map<String, dynamic> row) =>
      '${row['stage_name'] ?? ''}'.trim();

  /// A stage row is done when the server says so, in either of its two status
  /// columns (the board and the phone both read both).
  static bool _done(Map<String, dynamic> row) {
    const done = {'Completed', 'Approved', 'Cancelled'};
    return done.contains('${row['stage_status'] ?? row['status'] ?? ''}');
  }

  /// The card's lamp, from the two things this adapter actually holds: the
  /// post's own status and its stage rows.
  ///
  /// The web draws a green tick when every stage is done, an amber warning when
  /// a stage moved without a name, an amber pulse while a stage waits for
  /// review, a red pulse while somebody is working, and an empty ring when
  /// nothing is known (app.css, `.pcard-lamp-*`). Four of those five are
  /// decidable from the rows below. The fifth - moved but not assigned - needs
  /// the payload's `is_moved_not_assigned`, which nothing in this tree reads or
  /// supplies, so it is not guessed here: a card in that state keeps whatever
  /// the rows say and the gap is named in the report rather than invented into
  /// the picture.
  ///
  /// A post with no status and no stage rows answers null, and the card draws
  /// its empty ring: an absent answer is not a red card.
  BoardCardSignal? _signalOf(BoardPost post) {
    final status = post.status;
    if (status == 'Completed' || status == 'Published') {
      return BoardCardSignal.approved;
    }
    final rows = _postStages[post.postId] ?? const <BoardPostStage>[];
    if (rows.isNotEmpty && rows.every(_rowFinished)) {
      return BoardCardSignal.finished;
    }
    if (status == 'In Progress') return BoardCardSignal.active;
    return null;
  }

  bool _rowFinished(BoardPostStage row) {
    const done = {'Completed', 'Approved', 'Cancelled'};
    return done.contains(row.stageStatus ?? row.status ?? '');
  }

  static bool _isReview(String name) {
    final n = name.trim().toLowerCase();
    return n == 'review' || n == 'مراجعة';
  }

  bool get _canMutate =>
      !_disposed &&
      !_invalidated &&
      _api != null &&
      _livePayload != null &&
      _viewState == BoardViewState.ready;

  // ------------------------------------------------------- queued writes
  //
  // With no line the board used to hide every verb. The person asked for the
  // opposite: tap it, see it at once, and let it land when the line is back.
  // A verb is offered offline only when the server declares the mutation, so
  // the queue can never hold a write the server would refuse on reconnect.
  // Which verbs those are, and why the rest are not, is in
  // docs/offline-writes.md.

  bool _queues(String entityType, String action) =>
      !_disposed &&
      !_invalidated &&
      _api != null &&
      (_app.engine?.canQueue(entityType, action) ?? false);

  bool get _queuesPostSave => _queues('workflow', 'update');
  bool get _queuesMove => _queues('workflow', 'move');
  bool get _queuesAssign => _queues('stage', 'assign') || _queues('workflow', 'add_stage');
  bool get _queuesSubmit => _queues('stage', 'submit');

  /// Queues one board write and redraws the card from the mirror, which now
  /// carries the person's own words over the server's copy.
  void _queueBoardWrite(
    String entityType,
    String entityId, {
    required String action,
    Map<String, dynamic> changes = const {},
    Map<String, dynamic>? body,
    Map<String, dynamic>? shown,
  }) {
    final engine = _app.engine;
    if (engine == null) {
      throw StateError('The board is not open for this account.');
    }
    engine.queueWrite(
      entityType,
      entityId,
      action: action,
      changes: changes,
      body: body,
      shown: shown,
    );
    _reload();
    notifyListeners();
    unawaited(_app.syncNow());
  }

  /// Whether this card has a write still waiting for a line.
  @override
  bool hasQueuedWrite(int postId) {
    final engine = _app.engine;
    if (engine == null) return false;
    return engine
        .opsForEntity('workflow', '$postId')
        .any((op) => op.state == 'pending' || op.state == 'failed');
  }

  bool _hasPost(int postId) {
    final posts = _livePayload?['posts'];
    if (posts is List) {
      return posts.any((p) => p is Map && _rowInt(p['workflow_instance_id']) == postId);
    }
    // With no line the card on screen is the mirror's, and that is the record
    // a queued write would name.
    return _cards.any((card) => card.postId == postId);
  }

  List<Map<String, dynamic>> _rowsOf(int postId) => [
    for (final row in _stageRows)
      if (_rowInt(row['workflow_instance_id']) == postId) row,
  ];

  /// Where the card stands in the template, or null when that cannot be known.
  ///
  /// Null is a real answer and it does NOT mean "the beginning": a card whose
  /// stage cannot be placed must be offered no move at all. The first version
  /// answered -1, every caller read that as "before the first stage", and a
  /// card in Review was therefore offered the three columns behind it while
  /// the column ahead was withheld (Hisham, 2026-12-21: it goes backwards and
  /// will not go forwards).
  ///
  /// It is resolved from what the payload states, in this order, and nothing is
  /// inferred from a position:
  ///   1. the card's current stage row's `template_stage_id`, which is the
  ///      relation the server carries for exactly this (migration 115);
  ///   2. the row's own stage name, either language, trimmed and without case,
  ///      against the template's.
  int? _hereIndex(int postId) {
    final template = _templateRows;
    if (template.isEmpty) return null;
    final rows = _rowsOf(postId);
    if (rows.isEmpty) return null;
    final open = [
      for (final row in rows)
        if (!_done(row)) row,
    ]..sort((a, b) => (_rowInt(a['stage_number']) ?? 0).compareTo(_rowInt(b['stage_number']) ?? 0));
    final here = open.isNotEmpty ? open.first : rows.last;
    final templateId = _rowInt(here['template_stage_id']);
    if (templateId != null) {
      final byId = template.indexWhere(
        (row) => _rowInt(row['template_stage_id']) == templateId,
      );
      if (byId >= 0) return byId;
    }
    final name = _label(here).toLowerCase();
    if (name.isNotEmpty) {
      final byName = template.indexWhere(
        (row) =>
            _label(row).toLowerCase() == name ||
            '${row['stage_name_en'] ?? ''}'.trim().toLowerCase() == name,
      );
      if (byName >= 0) return byName;
    }
    debugPrint(
      'board: card $postId stands on a stage this board cannot place; '
      'no move is offered for it',
    );
    return null;
  }

  static String _roleOf(Map<String, dynamic> row) =>
      '${row['role'] ?? ''}'.trim().toLowerCase();

  /// The stages this card may be moved to, by the server's own rule: forward
  /// only, plus the free run between the review row and the publishing row in
  /// both directions (backend production_board.py, move_post). Derived from
  /// the template's ROLES, never from positions - a rule that counts positions
  /// changes meaning the moment a stage is added.
  ///
  /// The last template row is left out of the forward run on purpose: that
  /// column is reached by the publish action, which is what the free run is.
  List<int> _moveTargets(int postId) {
    final here = _hereIndex(postId);
    if (here == null) return const [];
    final template = _templateRows;
    final hereRole = _roleOf(template[here]);
    final targets = <int>[];
    for (var i = 0; i < template.length; i++) {
      if (i == here) continue;
      final role = _roleOf(template[i]);
      final forward = i > here && i < template.length - 1;
      final lane = (hereRole == 'review' && role == 'publishing') ||
          (hereRole == 'publishing' && role == 'review');
      if (!forward && !lane) continue;
      final id = _rowInt(template[i]['template_stage_id']);
      if (id != null) targets.add(id);
    }
    return targets;
  }

  /// The stage's own departments, from the payload the board already carries.
  List<int> _departmentIds(String stageName) {
    final map = _livePayload?['stage_departments'];
    if (map is Map) {
      final ids = map[stageName];
      if (ids is List) {
        return [
          for (final id in ids)
            if (_rowInt(id) != null) _rowInt(id)!,
        ];
      }
    }
    return const [];
  }

  /// The people who work a stage: the employees in the stage's departments.
  /// A stage with no department, or a department with nobody in it, answers
  /// nobody, which is what the card then says out loud.
  Future<List<BoardPerson>> _peopleOf(String stageName) async {
    final api = _api;
    if (api == null || stageName.isEmpty || _isReview(stageName)) return const [];
    final ids = _departmentIds(stageName);
    if (ids.isEmpty) return const [];
    final result = await api.get('/employees');
    final list = result.list;
    if (!result.ok || list == null) return const [];
    final people = <BoardPerson>[];
    for (final employee in list) {
      if (employee is! Map) continue;
      final department = _rowInt(employee['department_id']);
      final id = _rowInt(employee['user_id']) ?? _rowInt(employee['id']);
      final name = '${employee['full_name'] ?? employee['name'] ?? ''}'.trim();
      if (department == null || id == null || name.isEmpty) continue;
      if (!ids.contains(department)) continue;
      people.add(BoardPerson(id, name));
    }
    people.sort((a, b) => a.name.compareTo(b.name));
    return people;
  }

  /// The template's first stage, which is where a new card starts.
  ///
  /// The server numbers a card's stages from 1, and the web always creates the
  /// first one as stage 1 carrying the template's own first stage name
  /// (web-erp/Features/ProductionBoard/Services/ProductionBoardApiService.cs,
  /// CreateCardAsync). The name is the template's, not the column's label: the
  /// label is translated for the window, and a card must not be filed under a
  /// stage called "Content" just because the window was in English.
  StageTemplateEntry? get _firstTemplateStage {
    final live = _livePayload;
    if (live == null) return null;
    final template = stageTemplateFrom(live['template']);
    return template.isEmpty ? null : template.first;
  }

  /// The "+" writes a new card, and it is offered only on the stage where a
  /// card actually starts. Pressing it on another column would file the card
  /// somewhere the person did not press, so it stays off there.
  @override
  bool canCreate(int stageId) {
    if (!_canMutate || _projectId == null) return false;
    final first = _firstTemplateStage;
    return first != null && first.templateStageId == stageId;
  }

  @override
  bool canAssign(int postId) => (_canMutate || _queuesAssign) && _hasPost(postId);

  @override
  bool canMove(int postId) => (_canMutate || _queuesMove) && _hasPost(postId);

  /// Whether a drag of this card may land on this column. The columns and the
  /// Move picker answer from one function, so the gesture and the button can
  /// never disagree about where a card may go.
  @override
  bool acceptsDrop(BoardPost post, BoardDropTarget target) {
    if (target.kind == BoardDropKind.publish) {
      // The published column is a real destination, not a decoration: the web
      // has no other way to complete a card.
      return target.stageId == null && _canPublish(post.postId);
    }
    if (target.kind != BoardDropKind.stage || target.stageId == null) {
      return false;
    }
    if (!canMove(post.postId)) return false;
    return _moveTargets(post.postId).contains(target.stageId);
  }

  /// The one column a drag lights up, for the older single-target contract.
  @override
  BoardDropTarget? dragTarget(BoardPost post) {
    if (!canMove(post.postId)) return null;
    final targets = _moveTargets(post.postId);
    if (targets.isEmpty) return null;
    return (kind: BoardDropKind.stage, stageId: targets.first);
  }

  @override
  Future<void> drop(BoardPost snapshot, BoardDropTarget target) async {
    if (!acceptsDrop(snapshot, target)) {
      throw StateError('That is not a stage this card may go to.');
    }
    if (target.kind == BoardDropKind.publish) {
      await _publish(snapshot.postId);
      return;
    }
    await move(snapshot.postId, target.stageId!);
  }

  /// Whether the card is standing on the publishing row, which is the only
  /// place a publish can start from.
  bool _standsOnPublishing(int postId) {
    final here = _hereIndex(postId);
    if (here == null) return false;
    return _roleOf(_templateRows[here]) == 'publishing';
  }

  bool _canPublish(int postId) =>
      _canMutate && _hasPost(postId) && _standsOnPublishing(postId);

  /// Publishing IS the post's Completed status. "Published" is not in the
  /// server's vocabulary and it refuses it - the web learned that on
  /// 2026-12-06 and its PublishAsync sends "Completed" for exactly this
  /// reason. The expected status is the one the card carries now, so a card
  /// somebody else changed in the meantime is refused instead of overwritten.
  ///
  /// This is the one step on the board that has no button anywhere: the web
  /// completes a card by dragging it into the published column and by nothing
  /// else, so on the desktop it only becomes reachable once the drag works.
  Future<void> _publish(int postId) async {
    final api = _api;
    if (api == null || !_canPublish(postId)) {
      throw StateError('The board is not open for this account.');
    }
    final status = '${_postRow(postId)?['status'] ?? ''}'.trim();
    final result = await api.post(
      '/workflows/$postId/transitions',
      body: {
        'status': 'Completed',
        'reason': null,
        if (status.isNotEmpty) 'expected_status': status,
      },
    );
    if (!result.ok) throw StateError(_refusal(result));
    await _refreshLive();
  }

  Map<String, dynamic>? _postRow(int postId) {
    final posts = _livePayload?['posts'];
    if (posts is! List) return null;
    for (final row in posts) {
      if (row is Map && _rowInt(row['workflow_instance_id']) == postId) {
        return Map<String, dynamic>.from(row);
      }
    }
    return null;
  }

  /// Assign lists the work stages ahead: Review is not offered, because it
  /// belongs to top management and has no assignee at all, and the last column
  /// is publishing, not work (the same two exclusions as the web and the phone).
  @override
  Future<List<BoardDestination>> assignmentStages(int postId) async {
    if (!canAssign(postId)) return const [];
    final template = _templateRows;
    final here = _hereIndex(postId);
    if (here == null) return const [];
    final stages = <BoardDestination>[];
    for (var i = here + 1; i < template.length - 1; i++) {
      final name = _label(template[i]);
      if (name.isEmpty || _isReview(name)) continue;
      stages.add(
        BoardDestination(
          _rowInt(template[i]['template_stage_id']) ?? i,
          name,
          peopleCount: (await _peopleOf(name)).length,
        ),
      );
    }
    return stages;
  }

  @override
  Future<List<BoardPerson>> departmentPeople(int postId, int stageId) async {
    final template = _templateRows;
    for (final row in template) {
      if ((_rowInt(row['template_stage_id']) ?? -1) != stageId) continue;
      return _peopleOf(_label(row));
    }
    return const [];
  }

  /// Names the person on the stage the card is GOING to, and nothing else: the
  /// card does not move, and the stage it is leaving keeps its own performer
  /// (Hisham, Dec 17 2026 on the web; the phone has followed it since).
  @override
  Future<BoardAssignment> assign(int postId, int stageId, int personId) async {
    final api = _api;
    if (api == null || !canAssign(postId)) {
      throw StateError('The board is not open for this account.');
    }
    final template = _templateRows;
    var target = '';
    for (final row in template) {
      if ((_rowInt(row['template_stage_id']) ?? -1) == stageId) target = _label(row);
    }
    if (target.isEmpty) throw StateError('That stage is not on the board.');
    // The rows the server holds now, not the ones this adapter last drew: the
    // card may have gained the target stage since the last read, and creating a
    // second row for a stage it already carries is the duplicate the web fixed
    // on Dec 9 2026.
    final rows = _rowsOf(postId);
    final waiting = [
      for (final row in rows)
        if (_label(row) == target && !_done(row)) row,
    ]..sort((a, b) => (_rowInt(a['stage_number']) ?? 0).compareTo(_rowInt(b['stage_number']) ?? 0));
    final ApiResult result;
    if (_livePayload == null) {
      // No line: naming the person on the stage the card is going to is a
      // field on a row the card already carries, or a new row the server
      // creates. Both are queued; the card shows the name at once.
      if (waiting.isNotEmpty) {
        final rowId = _rowInt(waiting.first['stage_instance_id']);
        if (rowId == null) throw StateError('That stage has no row to name.');
        _queueBoardWrite(
          'stage',
          '$rowId',
          action: 'assign',
          changes: {'performer_user_id': personId},
          shown: {'performer_user_id': personId, 'stage_status': 'Assigned'},
        );
      } else {
        var number = 0;
        for (final row in rows) {
          final n = _rowInt(row['stage_number']) ?? 0;
          if (n > number) number = n;
        }
        _queueBoardWrite(
          'workflow',
          '$postId',
          action: 'add_stage',
          body: {
            'stage_number': number + 1,
            'stage_name': target,
            'status': 'Assigned',
            'performer_user_id': personId,
          },
        );
      }
      var queuedName = '';
      for (final person in await _peopleOf(target)) {
        if (person.id == personId) queuedName = person.name;
      }
      return BoardAssignment(queuedName.isEmpty ? '$personId' : queuedName, stageLabel: target);
    }
    if (waiting.isNotEmpty) {
      final rowId = _rowInt(waiting.first['stage_instance_id']);
      if (rowId == null) throw StateError('That stage has no row to name.');
      result = await api.patch(
        '/workflow-stage-instances/$rowId',
        body: {'performer_user_id': personId},
      );
    } else {
      var number = 0;
      for (final row in rows) {
        final n = _rowInt(row['stage_number']) ?? 0;
        if (n > number) number = n;
      }
      result = await api.post(
        '/workflows/$postId/stages',
        body: {
          'stage_number': number + 1,
          'stage_name': target,
          'status': 'Assigned',
          'performer_user_id': personId,
        },
      );
    }
    if (!result.ok) throw StateError(_refusal(result));
    await _refreshLive();
    var name = '';
    for (final person in await _peopleOf(target)) {
      if (person.id == personId) name = person.name;
    }
    return BoardAssignment(name.isEmpty ? '$personId' : name, stageLabel: target);
  }

  /// Move lists every stage ahead of the card, Review included: Review takes no
  /// person, and it is the one destination that needs none.
  @override
  Future<List<BoardDestination>> moveStages(int postId) async {
    if (!canMove(postId)) return const [];
    final template = _templateRows;
    final stages = <BoardDestination>[];
    for (final id in _moveTargets(postId)) {
      for (final row in template) {
        if (_rowInt(row['template_stage_id']) != id) continue;
        final name = _label(row);
        if (name.isNotEmpty) stages.add(BoardDestination(id, name));
      }
    }
    return stages;
  }

  @override
  Future<void> move(int postId, int stageId) async {
    final api = _api;
    if (api == null || !canMove(postId)) {
      throw StateError('The board is not open for this account.');
    }
    final template = _templateRows;
    var target = '';
    for (final row in template) {
      if ((_rowInt(row['template_stage_id']) ?? -1) == stageId) target = _label(row);
    }
    if (target.isEmpty) throw StateError('That stage is not on the board.');
    final rows = _rowsOf(postId);
    final open = [
      for (final row in rows)
        if (!_done(row)) row,
    ]..sort((a, b) => (_rowInt(a['stage_number']) ?? 0).compareTo(_rowInt(b['stage_number']) ?? 0));
    final currentRow = open.isNotEmpty ? open.first : (rows.isEmpty ? null : rows.last);
    // The person on the stage the card lands on, never the one it leaves: a
    // stage's performer is that stage's own decision (Hisham, 2026-12-16).
    var performer = 0;
    for (final row in rows) {
      if (_label(row) == target && !_done(row)) performer = _rowInt(row['performer_user_id']) ?? 0;
    }
    if (_livePayload == null) {
      // No line: the move is queued with the stage's name, and the card is
      // drawn in the destination column when the card already carries that
      // stage's row. When it does not, the server is what creates the row, so
      // the card keeps its column and shows the move as waiting instead of
      // claiming a position it cannot know.
      final row = _rowForStage(postId, target);
      _queueBoardWrite(
        'workflow',
        '$postId',
        action: 'move',
        body: {
          'stage_name': target,
          'approve_current': true,
          if (_rowInt(currentRow?['stage_instance_id']) != null)
            'stage_instance_id': _rowInt(currentRow!['stage_instance_id']),
          if (performer > 0) 'performer_user_id': performer,
        },
        shown: row == null ? null : {'current_stage_instance_id': row},
      );
      return;
    }
    final result = await api.post(
      '/production-board/posts/$postId/move',
      body: {
        'stage_name': target,
        'approve_current': true,
        if (_rowInt(currentRow?['stage_instance_id']) != null)
          'stage_instance_id': _rowInt(currentRow!['stage_instance_id']),
        if (performer > 0) 'performer_user_id': performer,
      },
    );
    if (!result.ok) throw StateError(_refusal(result));
    await _refreshLive();
  }

  /// The row the card already carries for a stage, if it carries one: with no
  /// line that row is the only id the client can name, because the server is
  /// what creates a stage row the card does not have yet.
  int? _rowForStage(int postId, String stageName) {
    for (final row in _rowsOf(postId)) {
      if (_label(row) == stageName && !_done(row)) return _rowInt(row['stage_instance_id']);
    }
    return null;
  }

  /// The server's own reason when it gave one, in the board's language: the
  /// generic "could not save" hid a 409 that said exactly what was wrong.
  static String _refusal(ApiResult result) {
    final message = (result.message ?? '').trim();
    return message.isEmpty ? 'refused:${result.status ?? 0}' : message;
  }

  // ---------------------------------------------------------------------
  // The card's own verbs (2026-12-19)
  //
  // Every route below was read off the live web board on 2026-12-19 while its
  // own buttons were pressed with the request captured and aborted before it
  // left the browser, so nothing on the server was written by the reading:
  //
  //   save          PATCH /workflows/{id}
  //                 {title, content_text, planned_date, expected_output,
  //                  content_links}
  //   stage in      POST  /production-board/stages/{instance}/act
  //                 {action: "submit", comments: null}
  //   to review     POST  /production-board/posts/{id}/move
  //                 {stage_name: "مراجعة", approve_current: true,
  //                  stage_instance_id, performer_user_id: null}
  //   return        POST  /production-board/posts/{id}/return-to  {}
  //   delete        POST  /workflows/{id}/delete-forever  {reason}
  //
  // "البوست خلص" is the save and then the content stage's submit: the web
  // sends the first and the second follows it, and only the first could be
  // captured without writing to the live post, so the pair is written here
  // the way the two separate buttons already behave.
  // ---------------------------------------------------------------------

  /// The stage the card stands on, by name: its first open row, else its last.
  String _hereName(int postId) {
    final rows = _rowsOf(postId);
    if (rows.isEmpty) return '';
    final open = [
      for (final row in rows)
        if (!_done(row)) row,
    ]..sort(
        (a, b) => (_rowInt(a['stage_number']) ?? 0).compareTo(
          _rowInt(b['stage_number']) ?? 0,
        ),
      );
    return _label(open.isNotEmpty ? open.first : rows.last);
  }

  bool _isContent(String name) {
    final n = name.trim();
    return n == 'كونتنت' || n.toLowerCase() == 'content';
  }

  bool _isMedia(String name) {
    final n = name.trim();
    return n == 'ميديا برودكشن' || n.toLowerCase() == 'media production';
  }

  bool _isPublishReady(String name) {
    final n = name.trim();
    return n == 'جاهز للنشر' || n.toLowerCase() == 'ready to publish';
  }

  String _reviewName() {
    for (final row in _templateRows) {
      final name = _label(row);
      if (_isReview(name)) return name;
    }
    return 'مراجعة';
  }

  int? _hereInstance(int postId) {
    final rows = _rowsOf(postId);
    if (rows.isEmpty) return null;
    final open = [
      for (final row in rows)
        if (!_done(row)) row,
    ]..sort(
        (a, b) => (_rowInt(a['stage_number']) ?? 0).compareTo(
          _rowInt(b['stage_number']) ?? 0,
        ),
      );
    return _rowInt((open.isNotEmpty ? open.first : rows.last)['stage_instance_id']);
  }

  @override
  bool canSavePost(int postId) =>
      ((_canMutate) || _queuesPostSave) && _hasPost(postId);

  @override
  Future<void> savePost(int postId, BoardPostDraft draft) async {
    final api = _api;
    if (api == null || !canSavePost(postId)) {
      throw StateError('The board is not open for this account.');
    }
    final fields = <String, dynamic>{
      'title': draft.title,
      'content_text': draft.content,
      'planned_date': draft.plannedDate,
      'expected_output': draft.brief,
      'content_links': draft.links,
    };
    if (_livePayload == null) {
      // No line: the words go into the queue in order and the card shows them
      // at once, from the mirror.
      _queueBoardWrite('workflow', '$postId', action: 'update', changes: fields);
      return;
    }
    final result = await api.patch(
      '/workflows/$postId',
      body: fields,
    );
    if (!result.ok) throw StateError(_refusal(result));
    await _refreshLive();
  }

  @override
  bool canFinishPost(int postId) =>
      _canMutate && _hasPost(postId) && _isContent(_hereName(postId));

  @override
  Future<void> finishPost(int postId, BoardPostDraft draft) async {
    if (!canFinishPost(postId)) {
      throw StateError('The board is not open for this account.');
    }
    await savePost(postId, draft);
    await finishStage(postId);
  }

  @override
  bool canFinishStage(int postId) {
    if ((!_canMutate && !_queuesSubmit) || !_hasPost(postId)) return false;
    final here = _hereName(postId);
    return here.isNotEmpty &&
        !_isReview(here) &&
        !_isPublishReady(here);
  }

  @override
  Future<void> finishStage(int postId) async {
    final api = _api;
    final instance = _hereInstance(postId);
    if (api == null || !canFinishStage(postId) || instance == null) {
      throw StateError('The board is not open for this account.');
    }
    if (_livePayload == null) {
      _queueBoardWrite(
        'stage',
        '$instance',
        action: 'submit',
        body: const {'action': 'submit', 'comments': null},
        shown: const {'stage_status': 'Completed'},
      );
      return;
    }
    final result = await api.post(
      '/production-board/stages/$instance/act',
      body: {'action': 'submit', 'comments': null},
    );
    if (!result.ok) throw StateError(_refusal(result));
    await _refreshLive();
  }

  @override
  bool canSendToReview(int postId) =>
      _canMutate && _hasPost(postId) && _isMedia(_hereName(postId));

  @override
  Future<void> sendToReview(int postId) async {
    final api = _api;
    final instance = _hereInstance(postId);
    if (api == null || !canSendToReview(postId)) {
      throw StateError('The board is not open for this account.');
    }
    if (_livePayload == null) {
      final row = _rowForStage(postId, _reviewName());
      _queueBoardWrite(
        'workflow',
        '$postId',
        action: 'move',
        body: {
          'stage_name': _reviewName(),
          'approve_current': true,
          if (instance != null) 'stage_instance_id': instance,
          'performer_user_id': null,
        },
        shown: row == null ? null : {'current_stage_instance_id': row},
      );
      return;
    }
    final result = await api.post(
      '/production-board/posts/$postId/move',
      body: {
        'stage_name': _reviewName(),
        'approve_current': true,
        if (instance != null) 'stage_instance_id': instance,
        'performer_user_id': null,
      },
    );
    if (!result.ok) throw StateError(_refusal(result));
    await _refreshLive();
  }

  @override
  bool canReturnToWork(int postId) {
    if ((!_canMutate && !_queues('workflow', 'return')) || !_hasPost(postId)) return false;
    final here = _hereName(postId);
    return here.isNotEmpty && !_isContent(here);
  }

  @override
  Future<void> returnToWork(int postId) async {
    final api = _api;
    if (api == null || !canReturnToWork(postId)) {
      throw StateError('The board is not open for this account.');
    }
    if (_livePayload == null) {
      // One stage back, and the server decides which row that is: the same
      // shape as a move, so it queues the same way.
      _queueBoardWrite('workflow', '$postId', action: 'return', body: const <String, Object?>{});
      return;
    }
    final result = await api.post(
      '/production-board/posts/$postId/return-to',
      body: const <String, Object?>{},
    );
    if (!result.ok) throw StateError(_refusal(result));
    await _refreshLive();
  }

  @override
  bool canDeletePost(int postId) => _canMutate && _hasPost(postId);

  /// Why "حذف" is not offered with no line: a delete replayed hours later can
  /// land on a card somebody else has moved on, and nothing can undo it. It
  /// stays a button that needs the server, and the screen says so instead of
  /// hiding it.

  @override
  Future<void> deletePost(int postId) async {
    final api = _api;
    if (api == null || !canDeletePost(postId)) {
      throw StateError('The board is not open for this account.');
    }
    final result = await api.post(
      '/workflows/$postId/delete-forever',
      body: const {'reason': 'حذف الكارت من البورد'},
    );
    if (!result.ok) throw StateError(_refusal(result));
    await _refreshLive();
  }

  @override
  bool canAddLink(int postId) => _canMutate && _hasPost(postId);

  /// Creates a content card the way the web does it, in the two calls the
  /// server actually has: the post, then its first stage.
  ///
  /// The month on screen goes as `monthly_plan_id`. Without one the server
  /// refuses a project that already has an active plain workflow ("An active
  /// workflow already exists for this project"), and that refusal is passed on
  /// rather than worked around.
  ///
  /// The first stage goes to the project's account manager, as the web does:
  /// the card belongs to him until somebody real is put on it. When the project
  /// has no account manager the stage is created with nobody on it, and the
  /// board's own Assign puts someone there - the server accepts that, and it is
  /// better than refusing to create the card at all.
  @override
  Future<void> createContent(int stageId, String title) async {
    final api = _api;
    final project = _projectId;
    final first = _firstTemplateStage;
    if (api == null || project == null || first == null || !canCreate(stageId)) {
      throw StateError('The board is not open for this account.');
    }
    final trimmed = title.trim();
    if (trimmed.isEmpty) throw StateError('A card needs a title.');
    final plan = int.tryParse(_monthId ?? '');
    final performer = await _projectAccountManager(api, project);
    final created = await api.post(
      '/projects/$project/workflows',
      body: {
        'status': 'Draft',
        'title': trimmed,
        if (plan != null) 'monthly_plan_id': plan,
      },
    );
    if (created.kind != ApiResultKind.ok) throw StateError(_refusal(created));
    final workflow = _id(created.map?['workflow_instance_id']);
    if (workflow == null) throw StateError('Creating the card returned no id.');
    final stage = await api.post(
      '/workflows/$workflow/stages',
      body: {
        'stage_number': 1,
        'stage_name': first.name,
        'status': 'Assigned',
        'performer_user_id': performer,
      },
    );
    if (stage.kind != ApiResultKind.ok) throw StateError(_refusal(stage));
    await _refreshLive();
  }

  /// The project's account manager, or null when the project has none.
  ///
  /// One read, at the moment a card is created: the board's own payload carries
  /// the project's name but not its manager, and guessing a performer would put
  /// somebody's name on a card they never asked for.
  Future<int?> _projectAccountManager(PageApi api, int projectId) async {
    final result = await api.get('/internal/projects/$projectId');
    if (result.kind != ApiResultKind.ok) return null;
    return _id(result.map?['account_manager_user_id']);
  }

  // The web creates a plan with POST projects/{id}/monthly-plans carrying the
  // plan's period (MonthlyPlanCreate in the web bundle). The button is drawn
  // only while this adapter can actually do it.
  @override
  bool get canCreatePlan =>
      _sameAccount && _api != null && _projectId != null;

  @override
  Future<void> createPlan(int year, int month) async {
    final api = _api;
    final project = _projectId;
    if (!_sameAccount || api == null || project == null) {
      throw StateError('No monthly plan creation');
    }
    final result = await api.post(
      '/projects/$project/monthly-plans',
      body: {'period_year': year, 'period_month': month},
    );
    if (result.kind != ApiResultKind.ok) {
      throw StateError(result.message ?? 'Plan was not created');
    }
    _reload();
    notifyListeners();
    // The new plan reaches this board twice over: the live payload re-read
    // below, and the mirror's own sync, which reloads again when it lands.
    unawaited(_refreshLive());
    unawaited(_app.syncNow().catchError((Object _) {}));
  }
}
