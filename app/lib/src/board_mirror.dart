/// Account-bound adapter for the Production Board. The sync mirror supplies
/// posts, not tasks. The signed-in board read can supply additional facts but
/// never grants access to another project or another account.
library;

import 'dart:async';
import 'dart:convert';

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
    final plans = <int, ({String label, int period})>{};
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
        plans[id] = (label: label, period: (year ?? 0) * 12 + (month ?? 0));
      }
    }
    final sortedPlans = plans.entries.toList()
      ..sort((a, b) => b.value.period.compareTo(a.value.period));
    _months = [
      for (final entry in sortedPlans)
        BoardMonth('${entry.key}', entry.value.label),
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

  // No mutation is wired to this read-only adapter. In particular, generic
  // Move permission cannot prove a drag's exact source and target atomically.
  @override
  bool canCreate(int stageId) => false;
  @override
  bool canAssign(int postId) => false;
  @override
  bool canMove(int postId) => false;
  @override
  Future<List<BoardDestination>> assignmentStages(int postId) async => const [];
  @override
  Future<List<BoardPerson>> departmentPeople(int postId, int stageId) async =>
      const [];
  @override
  Future<BoardAssignment> assign(int postId, int stageId, int personId) async =>
      throw UnsupportedError('Board assignment unavailable');
  @override
  Future<List<BoardDestination>> moveStages(int postId) async => const [];
  @override
  Future<void> move(int postId, int stageId) async =>
      throw UnsupportedError('Board move unavailable');
  @override
  Future<void> createContent(int stageId, String title) async =>
      throw UnsupportedError('Board creation unavailable');
}
