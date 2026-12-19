/// The project records, read exactly as the web reads them.
///
/// The field names, their meaning and their nullability are the web's own
/// (`GET /internal/projects`, `GET /internal/projects/{id}`, the monthly plans,
/// the workflows, the audit trail, the task attachments, the branches and the
/// project's rooms), taken from the calls the web page itself makes. The
/// desktop does not invent a second shape for the same row: a field the server
/// stops sending leaves a null here rather than a guessed value, and every
/// screen shows the dash the web shows for it.
library;

import 'package:gempire_sync/gempire_sync.dart';

import '../../page_api.dart';

int? _int(Object? value) => switch (value) {
  int v => v,
  num v => v.toInt(),
  String v => int.tryParse(v.trim()),
  _ => null,
};

String? _string(Object? value) => switch (value) {
  String v => v,
  null => null,
  _ => value.toString(),
};

DateTime? _date(Object? value) {
  final raw = _string(value);
  if (raw == null || raw.isEmpty) return null;
  return DateTime.tryParse(raw);
}

/// One row of `GET /internal/projects` and the same body from
/// `GET /internal/projects/{id}`.
class ErpProject {
  const ErpProject({
    required this.id,
    required this.name,
    required this.clientName,
    this.clientId,
    this.serviceId,
    this.status = 'Active',
    this.accountManagerUserId,
    this.isArchived = false,
    this.description,
    this.activity,
    this.address,
  });

  factory ErpProject.fromJson(Map<String, dynamic> json) => ErpProject(
    id: _int(json['project_id']) ?? 0,
    name: _string(json['name']) ?? '',
    clientName: _string(json['client_name']) ?? '',
    clientId: _int(json['client_id']),
    serviceId: _int(json['service_id']),
    status: _string(json['status']) ?? 'Active',
    accountManagerUserId: _int(json['account_manager_user_id']),
    isArchived: json['is_archived'] == true || json['archived_at'] != null,
    description: _string(json['description']),
    activity: _string(json['activity']),
    address: _string(json['address']),
  );

  final int id;
  final String name;

  /// The client's own name, which the list prints under the project and the
  /// project page prints as the eyebrow over its title.
  final String clientName;
  final int? clientId, serviceId;

  /// Active / On Hold / Inactive, the server's own English words.
  final String status;
  final int? accountManagerUserId;
  final bool isArchived;
  final String? description, activity, address;

  /// The web's `EntityAvatar` shows the first letters of the name.
  String get initials {
    final words = name.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty);
    if (words.isEmpty) return '؟';
    return words
        .take(2)
        .map((w) => String.fromCharCode(w.runes.first))
        .join();
  }

  /// True when every free-text field the "Project information" card prints is
  /// empty, which is when the web says "No basic information recorded."
  bool get hasNoBasicInfo =>
      (description == null || description!.trim().isEmpty) &&
      (activity == null || activity!.trim().isEmpty) &&
      (address == null || address!.trim().isEmpty);
}

/// One row of `GET /internal/tasks?project_id={id}` and of
/// `GET /internal/tasks/by-project-ids`.
class ProjectTask {
  const ProjectTask({
    required this.id,
    required this.title,
    this.type = '',
    this.status = '',
    this.projectId,
    this.stageInstanceId,
    this.performerUserId,
    this.planId,
    this.dueDate,
    this.createdAt,
  });

  factory ProjectTask.fromJson(Map<String, dynamic> json) => ProjectTask(
    id: _int(json['task_id']) ?? 0,
    title: _string(json['title']) ?? '',
    type: _string(json['task_type']) ?? '',
    status: _string(json['status']) ?? '',
    projectId: _int(json['project_id']),
    stageInstanceId: _int(json['workflow_stage_instance_id']),
    performerUserId: _int(json['performer_user_id']),
    planId: _int(json['monthly_plan_id']),
    dueDate: _date(json['due_date']),
    createdAt: _date(json['created_at']),
  );

  final int id;
  final String title, type, status;

  /// The bulk read (`by-project-ids`) keeps the project on the row, so the list
  /// groups without a second call. The single-project read omits it.
  final int? projectId;
  final int? stageInstanceId, performerUserId, planId;
  final DateTime? dueDate, createdAt;

  /// The web counts a task as open unless it reached the end of its life:
  /// "Closed & Published" is the one status that takes it off the count.
  bool get isOpen => status != 'Closed & Published';
}

/// One row of `GET /projects/{id}/monthly-plans`.
class ProjectMonth {
  const ProjectMonth({
    required this.id,
    required this.year,
    required this.month,
    this.status = 'draft',
    this.isArchived = false,
  });

  factory ProjectMonth.fromJson(Map<String, dynamic> json) => ProjectMonth(
    id: _int(json['plan_id']) ?? 0,
    year: _int(json['period_year']) ?? 0,
    month: _int(json['period_month']) ?? 0,
    status: _string(json['status']) ?? 'draft',
    isArchived: json['is_archived'] == true,
  );

  final int id, year, month;
  final String status;
  final bool isArchived;
}

/// One row of `GET /projects/{id}/workflows`: a post, with the plan it belongs
/// to and the stage it is standing on.
class ProjectWorkflow {
  const ProjectWorkflow({
    required this.id,
    required this.title,
    this.status = '',
    this.planId,
  });

  factory ProjectWorkflow.fromJson(Map<String, dynamic> json) =>
      ProjectWorkflow(
        id: _int(json['workflow_instance_id']) ?? 0,
        title: _string(json['title']) ?? '',
        status: _string(json['status']) ?? '',
        planId: _int(json['monthly_plan_id']),
      );

  final int id;
  final String title, status;
  final int? planId;

  /// A cancelled post is not counted in a month's post total, which is how the
  /// web's "2 posts" and its plan card agree.
  bool get isCounted => status != 'Cancelled';
}

/// One row of `GET /audit-events`, which is the timeline.
class TimelineEvent {
  const TimelineEvent({
    required this.at,
    required this.action,
    this.actorUserId,
  });

  factory TimelineEvent.fromJson(Map<String, dynamic> json) => TimelineEvent(
    at: _date(json['occurred_at']),
    action: _string(json['action']) ?? '',
    actorUserId: _int(json['actor_user_id']),
  );

  final DateTime? at;

  /// The server's action code, e.g. `workflow_updated`.
  final String action;
  final int? actorUserId;

  /// The web's own rendering of the code: underscores become spaces and only
  /// the first letter is capitalised, so `task_file_uploaded` reads
  /// "Task file uploaded" and `production_board_stage_back_to_waiting` reads
  /// "Production board stage back to waiting" - lower-case "board" and all.
  String get label {
    final words = action.replaceAll('_', ' ').trim();
    if (words.isEmpty) return '';
    return '${words[0].toUpperCase()}${words.substring(1)}';
  }
}

/// One row of `GET /tasks/{id}/attachments`, joined to the task it belongs to:
/// the web's file card is titled with the task's own title.
class ProjectAttachment {
  const ProjectAttachment({
    required this.id,
    required this.taskTitle,
    this.uploadedByUserId,
    this.uploadedAt,
  });

  final int id;
  final String taskTitle;
  final int? uploadedByUserId;
  final DateTime? uploadedAt;
}

/// One row of `GET /internal/projects/{id}/branches`.
class ProjectBranch {
  const ProjectBranch({
    required this.id,
    this.address,
    this.contactName,
    this.phone,
  });

  factory ProjectBranch.fromJson(Map<String, dynamic> json) => ProjectBranch(
    id: _int(json['branch_id']) ?? _int(json['id']) ?? 0,
    address: _string(json['address']),
    contactName: _string(json['contact_name']),
    phone: _string(json['phone']),
  );

  final int id;
  final String? address, contactName, phone;
}

/// One room from `GET /communications/rooms?context_type=project`.
class ProjectRoom {
  const ProjectRoom({required this.id, required this.title});

  factory ProjectRoom.fromJson(Map<String, dynamic> json) => ProjectRoom(
    id: _int(json['room_id']) ?? _int(json['id']) ?? 0,
    title: _string(json['title']) ?? _string(json['name']) ?? '',
  );

  final int id;
  final String title;
}

/// Everything `/projects` draws, in one read.
class ProjectsListData {
  const ProjectsListData({required this.projects, required this.tasks});

  final List<ErpProject> projects;

  /// Every task across the listed projects, from the web's own bulk read.
  final List<ProjectTask> tasks;

  List<ProjectTask> tasksOf(int projectId) =>
      [for (final task in tasks) if (task.projectId == projectId) task];

  /// The web's open count: tasks that have not reached "Closed & Published".
  int openCount(int projectId) =>
      tasksOf(projectId).where((task) => task.isOpen).length;

  /// The web's next due: the earliest due date among the open tasks, or null
  /// for the dash it prints when nothing is dated.
  DateTime? nextDue(int projectId) {
    DateTime? earliest;
    for (final task in tasksOf(projectId)) {
      final due = task.dueDate;
      if (!task.isOpen || due == null) continue;
      if (earliest == null || due.isBefore(earliest)) earliest = due;
    }
    return earliest;
  }

  /// The web's action centre item for a project: the earliest-created open
  /// task, titled `Continue: "<task title>"`. A project with no open task has
  /// no item.
  ProjectTask? nextAction(int projectId) {
    ProjectTask? first;
    for (final task in tasksOf(projectId)) {
      if (!task.isOpen) continue;
      if (first == null ||
          (task.createdAt != null &&
              (first.createdAt == null ||
                  task.createdAt!.isBefore(first.createdAt!)))) {
        first = task;
      }
    }
    return first;
  }
}

/// Everything `/projects/{id}` draws, in one read.
class ProjectPageData {
  const ProjectPageData({
    required this.project,
    required this.tasks,
    required this.months,
    required this.workflows,
    required this.timeline,
    required this.attachments,
    required this.pendingApprovals,
    required this.branches,
    required this.rooms,
  });

  final ErpProject project;
  final List<ProjectTask> tasks;
  final List<ProjectMonth> months;
  final List<ProjectWorkflow> workflows;
  final List<TimelineEvent> timeline;
  final List<ProjectAttachment> attachments;
  final int pendingApprovals;
  final List<ProjectBranch> branches;
  final List<ProjectRoom> rooms;

  int get openTaskCount => tasks.where((task) => task.isOpen).length;

  ProjectTask? get nextAction {
    ProjectTask? first;
    for (final task in tasks) {
      if (!task.isOpen) continue;
      if (first == null ||
          (task.createdAt != null &&
              (first.createdAt == null ||
                  task.createdAt!.isBefore(first.createdAt!)))) {
        first = task;
      }
    }
    return first;
  }

  /// How many posts a month carries: the workflows in that plan that were not
  /// cancelled, which is the number the web prints on the month card.
  int postsIn(ProjectMonth month) => workflows
      .where((post) => post.planId == month.id && post.isCounted)
      .length;
}

/// The reads the two screens make. Every path is the web's own.
class ProjectReads {
  const ProjectReads(this.api);
  final PageApi api;

  /// `GET /internal/projects` and the web's bulk task read, which together are
  /// the whole list: the table's counts and the action centre both come from
  /// these two answers.
  Future<ProjectsListData?> loadList() async {
    final projects = await api.get(
      '/internal/projects',
      query: {'page': '1', 'page_size': '100'},
    );
    if (!projects.ok) return null;
    final rows = projects.map?['items'];
    if (rows is! List) return null;
    final list = <ErpProject>[];
    for (final row in rows) {
      if (row is Map<String, dynamic>) {
        final project = ErpProject.fromJson(row);
        if (project.id != 0) list.add(project);
      }
    }
    if (list.isEmpty) return const ProjectsListData(projects: [], tasks: []);
    final ids = list.map((project) => project.id).join(',');
    final tasks = await api.get(
      '/internal/tasks/by-project-ids',
      query: {'project_ids': ids},
    );
    return ProjectsListData(
      projects: list,
      tasks: tasks.ok ? tasksOf(tasks.json) : const [],
    );
  }

  /// Everything one project's page draws.
  ///
  /// The page is a fan of the web's own calls, made once: the project, its
  /// tasks, its plans, its workflows, the audit trail of those workflows, its
  /// branches, its rooms, and - per task - the files uploaded on it and the
  /// client approval links opened against it. Nothing here is a second refresh
  /// to patch a gap; it is the same set the web page reads before it paints.
  Future<ProjectPageData?> loadPage(int id) async {
    final project = await api.get('/internal/projects/$id');
    if (project.kind == ApiResultKind.notFound) {
      throw const ProjectReadFailure(ProjectReadFailureKind.notFound);
    }
    if (!project.ok) return null;
    final body = project.map;
    if (body == null) return null;
    final row = ErpProject.fromJson(body);
    if (row.id == 0) return null;

    final results = await Future.wait([
      api.get('/internal/tasks', query: {
        'project_id': '$id',
        'page_size': '100',
      }),
      api.get('/projects/$id/monthly-plans', query: {
        'include_archived': 'False',
      }),
      api.get('/projects/$id/workflows'),
      api.get('/internal/projects/$id/branches'),
      api.get('/communications/rooms', query: {
        'context_type': 'project',
        'context_entity_id': '$id',
      }),
    ]);
    final tasks = results[0].ok ? tasksOf(results[0].json) : const <ProjectTask>[];
    final months = results[1].ok
        ? _items(results[1].json, ProjectMonth.fromJson)
        : const <ProjectMonth>[];
    final workflows = results[2].ok
        ? _items(results[2].json, ProjectWorkflow.fromJson)
        : const <ProjectWorkflow>[];
    final branches = results[3].ok
        ? _items(results[3].json, ProjectBranch.fromJson)
        : const <ProjectBranch>[];
    final rooms = results[4].ok
        ? _items(results[4].json, ProjectRoom.fromJson)
        : const <ProjectRoom>[];

    // The timeline is the audit trail of this project's own workflows, newest
    // first, cut where the web's card cuts it.
    var timeline = const <TimelineEvent>[];
    if (workflows.isNotEmpty) {
      final ids = workflows.map((workflow) => workflow.id).join(',');
      final events = await api.get('/audit-events', query: {
        'related_workflow_instance_ids': ids,
        'sort': 'occurred_at',
        'direction': 'desc',
        'page_size': '40',
      });
      if (events.ok) timeline = _items(events.json, TimelineEvent.fromJson);
    }

    // The file cards and the approval count are per task, as on the web. The
    // list is capped so a project with hundreds of tasks cannot turn one open
    // into hundreds of calls; past the cap the card says what it read.
    final capped = tasks.take(_perTaskReadLimit).toList();
    final attachments = <ProjectAttachment>[];
    var pending = 0;
    final perTask = await Future.wait([
      for (final task in capped)
        Future.wait([
          api.get('/tasks/${task.id}/attachments'),
          api.get('/approval-links', query: {
            'page': '1',
            'page_size': '50',
            'task_id': '${task.id}',
          }),
        ]),
    ]);
    for (var i = 0; i < capped.length; i++) {
      final files = perTask[i][0];
      if (files.ok) {
        for (final entry in _rows(files.json)) {
          if (entry is! Map<String, dynamic>) continue;
          attachments.add(
            ProjectAttachment(
              id: _int(entry['attachment_id']) ?? 0,
              taskTitle: capped[i].title,
              uploadedByUserId: _int(entry['uploaded_by_user_id']),
              uploadedAt: _date(entry['uploaded_at']),
            ),
          );
        }
      }
      final links = perTask[i][1];
      if (links.ok) {
        for (final entry in _rows(links.json)) {
          if (entry is! Map<String, dynamic>) continue;
          final status = (_string(entry['status']) ?? '').toLowerCase();
          if (status.isEmpty || status == 'pending') pending++;
        }
      }
    }

    return ProjectPageData(
      project: row,
      tasks: tasks,
      months: months,
      workflows: workflows,
      timeline: timeline,
      attachments: attachments,
      pendingApprovals: pending,
      branches: branches,
      rooms: rooms,
    );
  }

  /// How many tasks one open may ask for files and approvals. The web asks for
  /// every task; a project large enough to matter is reported rather than
  /// turned into a burst of calls from a desktop window.
  static const _perTaskReadLimit = 40;
}

enum ProjectReadFailureKind { notFound }

class ProjectReadFailure implements Exception {
  const ProjectReadFailure(this.kind);
  final ProjectReadFailureKind kind;
}

/// The bulk task read answers a bare array on the deployed server and an
/// `items` envelope on the staff list endpoints; both are accepted, because
/// a screen that blanks out on one of them is worse than one that draws rows.
List<ProjectTask> tasksOf(Object? json) {
  final rows = _rows(json);
  return [
    for (final row in rows)
      if (row is Map<String, dynamic> && _int(row['task_id']) != null)
        ProjectTask.fromJson(row),
  ];
}

List<dynamic> _rows(Object? json) {
  if (json is List) return json;
  if (json is Map) {
    final items = json['items'];
    if (items is List) return items;
  }
  return const [];
}

List<T> _items<T>(Object? json, T Function(Map<String, dynamic>) build) => [
  for (final row in _rows(json))
    if (row is Map<String, dynamic>) build(row),
];

/// A short date the way the web writes one: "16 Dec" / "16 ديسمبر".
String projectShortDate(DateTime at, bool arabic) {
  const english = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];
  const arabicMonths = [
    'يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو',
    'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر',
  ];
  final month = arabic ? arabicMonths[at.month - 1] : english[at.month - 1];
  return '${at.day} $month';
}
