/// The board's data, read from the local mirror.
///
/// The board page takes a `BoardData` port and never touches the network or the
/// database itself. This is the implementation behind that port: it answers
/// from the copy the sync engine already keeps on this PC, so the board opens
/// and renders with no line, exactly like the rest of the client.
///
/// What it can answer today, and what it cannot, because the difference matters
/// to anyone reading a render of it:
///
/// **Answered from the mirror:** projects, plan months, stages (with their
/// publish steps), cards for the selected project and month, and the card
/// details the face draws - status, plan month, assignee.
///
/// **Not answered yet:** creating, assigning and moving. Those are server
/// mutations with their own permission rules, and a board that pretended to
/// them offline would show a card in a column it is not in. Every mutating
/// method here refuses, and every `can*` returns false, so the page draws no
/// action it cannot honour. When the mutations land they land here, once.
library;

import 'package:flutter/foundation.dart';
import 'package:gempire_sync/gempire_sync.dart';

import 'app_state.dart';
import 'screens/board_data.dart';

class MirrorBoardData extends BoardData {
  MirrorBoardData(this._app) {
    _reload();
  }

  final AppState _app;
  int? _projectId;
  String? _monthId;

  List<BoardProject> _projects = const [];
  List<BoardMonth> _months = const [];
  List<BoardStage> _stages = const [];
  List<TaskRow> _cards = const [];
  final Map<int, BoardCardDetails> _details = {};

  @override
  List<BoardProject> get projects => _projects;

  @override
  BoardProject? get activeProject {
    if (_projects.isEmpty) return null;
    final id = _projectId ?? _projects.first.id;
    for (final project in _projects) {
      if (project.id == id) return project;
    }
    return _projects.first;
  }

  @override
  void selectProject(int projectId) {
    _projectId = projectId;
    _reload();
    notifyListeners();
  }

  @override
  List<BoardMonth> get months => _months;

  @override
  BoardMonth? get activeMonth {
    if (_months.isEmpty) return null;
    final id = _monthId ?? _months.first.id;
    for (final month in _months) {
      if (month.id == id) return month;
    }
    return _months.first;
  }

  @override
  void selectMonth(String monthId) {
    _monthId = monthId;
    _reload();
    notifyListeners();
  }

  @override
  List<BoardStage> get stages => _stages;

  @override
  List<TaskRow> get cards => _cards;

  @override
  BoardCardDetails? details(int taskId) => _details[taskId];

  // Nothing here can be done from the mirror yet: a card that moved in a local
  // list while the server still has it in the old column is a lie the person
  // would act on. The page hides what these refuse.
  @override
  bool canCreate(int stageId) => false;

  @override
  bool canAssign(int taskId) => false;

  @override
  bool canMove(int taskId) => false;

  @override
  Future<List<BoardDestination>> assignmentStages(int taskId) async => const [];

  @override
  Future<List<BoardPerson>> departmentPeople(int taskId, int stageId) async => const [];

  @override
  Future<BoardAssignment> assign(int taskId, int stageId, int personId) async =>
      throw UnsupportedError('assigning from the desktop board is not wired to the server yet');

  @override
  Future<List<BoardDestination>> moveStages(int taskId) async => const [];

  @override
  Future<void> move(int taskId, int stageId) async =>
      throw UnsupportedError('moving a card from the desktop board is not wired to the server yet');

  @override
  Future<void> createContent(int stageId, String title) async =>
      throw UnsupportedError('creating a card from the desktop board is not wired to the server yet');

  /// Rebuilds everything from the mirror. Called on construction and whenever
  /// the selection changes; the page listens to the AppState for new syncs.
  void _reload() {
    final store = _app.store;
    if (store == null) {
      _projects = const [];
      _months = const [];
      _stages = const [];
      _cards = const [];
      _details.clear();
      return;
    }

    final employees = <int, String>{};
    for (final person in store.entitiesOfType('employee')) {
      final id = person['user_id'];
      final name = person['name'];
      if (id is int && name is String) employees[id] = name;
    }

    _projects = [
      for (final project in store.entitiesOfType('project'))
        if (project['project_id'] is int)
          BoardProject(project['project_id'] as int, '${project['title'] ?? project['name'] ?? ''}'),
    ];

    _months = [
      for (final plan in store.entitiesOfType('monthly_plan'))
        if (plan['monthly_plan_id'] is int)
          BoardMonth('${plan['monthly_plan_id']}', _monthLabel(plan)),
    ];

    _stages = [
      for (final stage in _app.stages)
        BoardStage(
          id: stage.stageId,
          label: stage.name,
          isContent: stage.number == 1,
          publishStep: _app.publishSteps[stage.stageId],
        ),
    ];

    final project = activeProject;
    final month = activeMonth;
    final stageIds = {for (final stage in _stages) stage.id};
    _cards = [];
    _details.clear();
    for (final task in _app.tasks) {
      final data = store.taskData(task.taskId);
      final taskProject = data?['project_id'];
      final taskMonth = data?['monthly_plan_id'];
      if (project != null && taskProject is int && taskProject != project.id) continue;
      if (month != null && taskMonth != null && '$taskMonth' != month.id) continue;
      // A card whose stage the mirror does not have still has to be somewhere:
      // it goes in the "no stage" bucket the page already draws.
      if (task.stageId != null && !stageIds.contains(task.stageId)) {
        // kept: the page groups by stageId and puts unknown ids in its own bucket
      }
      _cards.add(task);

      final performer = data?['performer_user_id'];
      final performerName = performer is int ? employees[performer] : null;
      final stage = _stages.where((s) => s.id == task.stageId).firstOrNull;
      _details[task.taskId] = BoardCardDetails(
        statusLabel: task.status,
        monthLabel: month?.label,
        assignment: performerName == null ? null : BoardAssignment(performerName, stageLabel: stage?.label),
        signal: _signalFor(task.status),
      );
    }
  }

  static BoardCardSignal? _signalFor(String? status) {
    switch (status) {
      case 'In Progress':
        return BoardCardSignal.active;
      case 'Task Under Review':
        return BoardCardSignal.warning;
      case 'Ready for Publishing Station':
      case 'At Publishing Station':
        return BoardCardSignal.approved;
      case 'Closed & Published':
        return BoardCardSignal.finished;
      default:
        return null;
    }
  }

  /// The plan's month as the board shows it, from whichever field the server
  /// fills. No fallback to a due date: a card with no plan month shows none.
  static String _monthLabel(Map<String, dynamic> plan) {
    final label = plan['label'] ?? plan['name'] ?? plan['title'];
    if (label is String && label.isNotEmpty) return label;
    final year = plan['year'];
    final month = plan['month'];
    if (year is int && month is int) return '$year-$month';
    return '';
  }
}

extension _FirstOrNull<T> on Iterable<T> {
  T? get firstOrNull => isEmpty ? null : first;
}

/// Kept for the page's own tests: a board with no data at all.
class EmptyBoardData extends BoardData {
  @override
  List<BoardProject> get projects => const [];
  @override
  BoardProject? get activeProject => null;
  @override
  void selectProject(int projectId) {}
  @override
  List<BoardMonth> get months => const [];
  @override
  BoardMonth? get activeMonth => null;
  @override
  void selectMonth(String monthId) {}
  @override
  List<BoardStage> get stages => const [];
  @override
  List<TaskRow> get cards => const [];
  @override
  BoardCardDetails? details(int taskId) => null;
  @override
  bool canCreate(int stageId) => false;
  @override
  bool canAssign(int taskId) => false;
  @override
  bool canMove(int taskId) => false;
  @override
  Future<List<BoardDestination>> assignmentStages(int taskId) async => const [];
  @override
  Future<List<BoardPerson>> departmentPeople(int taskId, int stageId) async => const [];
  @override
  Future<BoardAssignment> assign(int taskId, int stageId, int personId) async =>
      throw UnsupportedError('no data');
  @override
  Future<List<BoardDestination>> moveStages(int taskId) async => const [];
  @override
  Future<void> move(int taskId, int stageId) async => throw UnsupportedError('no data');
  @override
  Future<void> createContent(int stageId, String title) async => throw UnsupportedError('no data');
}
