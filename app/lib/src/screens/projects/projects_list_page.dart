// Keep the same Material import as the app until its dependency migrates.
// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:gempire_sync/gempire_sync.dart';

import '../../design/desktop_tokens.dart';
import '../../page_api.dart';
import '../clients/client_widgets.dart';
import '../finance/finance_dropdown.dart';
import '../finance/finance_reader.dart';
import '../finance/finance_widgets.dart';
import '../offline/offline_copy.dart';
import '../offline/offline_notice.dart';
import 'project_data.dart';
import 'project_strings.dart';

/// The projects list: `/projects` on the web.
///
/// The web's own page is the reference, and this screen carries the same things
/// in the same order: a heading with refresh and add, the client filter, the
/// search box, the count line, the twelve-project table with its six columns,
/// and the action centre beside it. It reads the same two endpoints the web
/// reads - `GET /internal/projects` for the rows and
/// `GET /internal/tasks/by-project-ids` for the open counts, the next due dates
/// and the action centre items - so the same record says the same thing on
/// both sides.
///
/// Two things the web's page has and this one does not, said out loud in the
/// report rather than drawn as if they worked: the create form behind
/// "+ إضافة مشروع" (the round's card list does not include it), and the
/// per-row responsible name (the project payload carries no such field, and
/// the web prints "غير مُسند" on all twelve rows).
class ProjectsListPage extends StatefulWidget {
  const ProjectsListPage({
    super.key,
    required this.api,
    this.onOpen,
    this.onUnauthorized,
    this.lastSync,
  });

  final PageApi api;

  /// Opens one project's own page. The shell owns routes, so it is told the id.
  final void Function(int projectId)? onOpen;
  final VoidCallback? onUnauthorized;

  /// When this PC last finished a sync, printed under the heading the way the
  /// web prints its freshness line.
  final DateTime? lastSync;

  @override
  State<ProjectsListPage> createState() => _ProjectsListPageState();
}

class _ProjectsListPageState extends State<ProjectsListPage> {
  final _reader = FinanceReader<ProjectsListData>();
  final _search = TextEditingController();

  String _client = '';
  String? _message;
  int? _busyProjectId;
  int? _confirmDeleteId;

  // The create panel behind "+ إضافة مشروع", which the web draws inline above
  // the table.
  bool _showAdd = false;
  bool _creating = false;
  String? _createNote;
  final _newName = TextEditingController();
  final _newInfo = TextEditingController();
  final _newActivity = TextEditingController();
  final _newAddress = TextEditingController();
  final List<TextEditingController> _newBranches = <TextEditingController>[];
  int? _newClientId;
  int? _newServiceId;
  List<({int id, String name})> _clients = const [];
  /// user_id -> name, for the table's المسؤول column. The project row carries
  /// the account manager's id and not their name, so the name is resolved from
  /// the employee list the server already sends - never guessed from the id.
  Map<int, String> _managerNames = const {};
  List<({int id, String name})> _services = const [];
  bool _servicesLoading = false;

  bool get _arabic => Directionality.of(context) == TextDirection.rtl;
  String _t(Word word) => _arabic ? word.ar : word.en;

  @override
  void initState() {
    super.initState();
    _search.addListener(_onSearchChanged);
    _refresh();
  }

  void _onSearchChanged() {
    if (mounted) setState(() {});
  }

  @override
  void didUpdateWidget(covariant ProjectsListPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (identical(widget.api, oldWidget.api)) return;
    _reader.clear();
    _client = '';
    _search.text = '';
    _refresh();
  }

  @override
  void dispose() {
    _search.removeListener(_onSearchChanged);
    _reader.dispose();
    _search.dispose();
    _newName.dispose();
    _newInfo.dispose();
    _newActivity.dispose();
    _newAddress.dispose();
    for (final branch in _newBranches) {
      branch.dispose();
    }
    super.dispose();
  }

  Future<void> _refresh() async {
    final api = widget.api;
    await _reader.load(() async {
      final data = await ProjectReads(api).loadList();
      return data ?? const ProjectsListData(projects: [], tasks: []);
    });
    if (!mounted || !identical(widget.api, api)) return;
    await _loadManagerNames();
  }

  /// The account managers' names, from `GET /internal/employees`. A project
  /// whose manager is not in that list keeps the web's "غير مُسند" rather than
  /// printing a bare id.
  Future<void> _loadManagerNames() async {
    final api = widget.api;
    final result = await api.get('/internal/employees');
    if (!mounted || !identical(widget.api, api)) return;
    final rows = result.ok ? result.list : null;
    if (rows == null) return;
    setState(() {
      _managerNames = {
        for (final row in rows)
          if (row is Map && row['user_id'] is int && row['name'] is String)
            row['user_id'] as int: row['name'] as String,
      };
    });
  }

  List<ErpProject> get _visible {
    final all = _reader.value?.projects ?? const <ErpProject>[];
    final term = _search.text.trim().toLowerCase();
    return [
      for (final project in all)
        if ((term.isEmpty ||
                project.name.toLowerCase().contains(term) ||
                project.clientName.toLowerCase().contains(term)) &&
            (_client.isEmpty || '${project.clientId}' == _client))
          project,
    ];
  }

  Future<void> _archive(ErpProject project) async {
    final api = widget.api;
    setState(() {
      _busyProjectId = project.id;
      _message = null;
    });
    final result = await api.post('/internal/projects/${project.id}/archive');
    if (!mounted || !identical(widget.api, api)) return;
    setState(() {
      _busyProjectId = null;
      _message = result.ok
          ? _t(Pj.archived)
          : result.kind == ApiResultKind.offline
          ? _t(Pj.offlineWrite)
          : result.status == 403
          ? _t(Pj.notAllowed)
          : _t(Pj.writeFailed);
    });
    if (result.ok) await _refresh();
  }

  Future<void> _delete(ErpProject project) async {
    final api = widget.api;
    setState(() {
      _busyProjectId = project.id;
      _message = null;
    });
    final result = await api.delete('/internal/projects/${project.id}');
    if (!mounted || !identical(widget.api, api)) return;
    setState(() {
      _busyProjectId = null;
      _confirmDeleteId = null;
      _message = result.ok
          ? _t(Pj.deleted)
          : result.kind == ApiResultKind.offline
          ? _t(Pj.offlineWrite)
          : result.status == 403
          ? _t(Pj.notAllowed)
          : _t(Pj.writeFailed);
    });
    if (result.ok) await _refresh();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _reader,
    builder: (context, _) {
      final refreshing = _reader.status == FinanceReadStatus.loading;
      final data = _reader.value;
      final rows = _visible;
      return FinancePageBody(
        eyebrow: _t(Pj.commandCenter),
        title: _t(Pj.myProjects),
        description: _t(Pj.projectsSubtitle),
        refreshLabel: refreshing ? _t(Pj.refreshing) : _t(Pj.refresh),
        onRefresh: refreshing ? null : _refresh,
        headingAction: FinanceButton(
          label: _showAdd ? _t(Pj.closeForm) : _t(Pj.addProject),
          onPressed: refreshing ? null : _toggleAdd,
        ),
        children: [
          if (_message != null) ...[
            Text(
              _message!,
              style: const TextStyle(fontSize: 13, color: DesktopTokens.accent),
            ),
            const SizedBox(height: DesktopTokens.space16),
          ],
          if (_showAdd) ...[
            _buildAddPanel(),
            const SizedBox(height: DesktopTokens.space24),
          ],
          if (widget.lastSync != null) ...[
            _freshnessLine(widget.lastSync!),
            const SizedBox(height: DesktopTokens.space16),
          ],
          _clientFilter(data),
          const SizedBox(height: DesktopTokens.space12),
          ClientTextField(controller: _search, hint: _t(Pj.searchHint)),
          const SizedBox(height: DesktopTokens.space12),
          // "Showing 0 of 0 projects in your scope" is a count of an answer
          // nobody gave: with no line there is no total to report.
          if (OfflineScope.isOnline(context))
            Text(
              Pj.showingCount(rows.length, data?.projects.length ?? 0, _arabic),
              style: const TextStyle(fontSize: 12, color: DesktopTokens.meta),
            ),
          const SizedBox(height: DesktopTokens.space16),
          if (refreshing && data == null)
            _loading()
          else if (data == null)
            // Offline is not a failed load: nothing was asked, so nothing
            // failed. The screen says what it has - nothing yet - instead of
            // reporting an error it never received.
            OfflineScope.isOffline(context)
                ? OfflineEmptyBody(arabic: _arabic, kind: OfflineClass.carried)
                : FinanceEmptyState(
                    eyebrow: _t(Pj.offlineTitle),
                    title: _t(Pj.loadFailedTitle),
                    description: _t(Pj.loadFailedBody),
                  )
          else if (data.projects.isEmpty)
            // "The server returned no projects in your scope" is only true
            // when the server answered. With no line it was never asked.
            OfflineScope.isOffline(context)
                ? OfflineEmptyBody(arabic: _arabic, kind: OfflineClass.carried)
                : FinanceEmptyState(
                    eyebrow: _t(Pj.myProjects),
                    title: _t(Pj.noProjectsTitle),
                    description: _t(Pj.noProjectsBody),
                  )
          else
            _body(data, rows),
        ],
      );
    },
  );

  /// The web's "+ إضافة مشروع": an inline form above the table, not a dialog.
  /// It opens with the client list the form needs, and closes with the same
  /// button, exactly as the web's own heading does.
  Future<void> _toggleAdd() async {
    if (_showAdd) {
      setState(() {
        _showAdd = false;
        _createNote = null;
      });
      return;
    }
    setState(() {
      _showAdd = true;
      _createNote = null;
    });
    if (_clients.isNotEmpty) return;
    final result = await widget.api.get(
      '/internal/clients',
      query: const {'page_size': '100'},
    );
    if (!mounted) return;
    final rows = result.ok ? result.list : null;
    if (rows == null) return;
    setState(() {
      _clients = [
        for (final row in rows)
          if (row is Map && row['client_id'] is int)
            (id: row['client_id'] as int, name: '${row['name'] ?? ''}'),
      ];
    });
  }

  /// The service picker is the client's own service lines, and it stays shut
  /// until a client is chosen: the web disables it and says "اختر عميلًا أولًا"
  /// rather than offering the whole catalogue.
  Future<void> _loadServices(int clientId) async {
    setState(() {
      _servicesLoading = true;
      _services = const [];
      _newServiceId = null;
    });
    final result = await widget.api.get(
      '/internal/services',
      query: {'client_id': '$clientId'},
    );
    if (!mounted) return;
    final rows = result.ok ? result.list : null;
    setState(() {
      _servicesLoading = false;
      _services = [
        if (rows != null)
          for (final row in rows)
            if (row is Map && row['service_id'] is int)
              (
                id: row['service_id'] as int,
                name: '${row['service_line_name'] ?? ''}',
              ),
      ];
    });
  }

  /// The create the web's حفظ performs: one project, then one branch per extra
  /// address. A branch is only sent when the project exists, so a refused
  /// create cannot leave branch rows behind on nothing.
  Future<void> _create() async {
    final name = _newName.text.trim();
    final clientId = _newClientId;
    if (name.isEmpty || clientId == null || _creating) return;
    setState(() {
      _creating = true;
      _createNote = null;
    });
    final api = widget.api;
    final result = await api.post(
      '/internal/projects',
      body: {
        'name': name,
        'client_id': clientId,
        if (_newServiceId != null) 'service_id': _newServiceId,
        if (_newInfo.text.trim().isNotEmpty)
          'description': _newInfo.text.trim(),
        if (_newActivity.text.trim().isNotEmpty)
          'activity': _newActivity.text.trim(),
        if (_newAddress.text.trim().isNotEmpty)
          'address': _newAddress.text.trim(),
      },
    );
    if (!mounted || !identical(widget.api, api)) return;
    if (!result.ok) {
      setState(() {
        _creating = false;
        _createNote = result.kind == ApiResultKind.offline
            ? _t(Pj.offlineWrite)
            : result.status == 403
            ? _t(Pj.notAllowed)
            : _t(Pj.writeFailed);
      });
      return;
    }
    final created = result.map;
    final createdId = created?['project_id'] is int
        ? created!['project_id'] as int
        : created?['id'] is int
        ? created!['id'] as int
        : null;
    var branchRefused = false;
    if (createdId != null) {
      for (final branch in _newBranches) {
        final address = branch.text.trim();
        if (address.isEmpty) continue;
        final added = await api.post(
          '/internal/projects/$createdId/branches',
          body: {'address': address},
        );
        if (!added.ok) branchRefused = true;
      }
    }
    if (!mounted) return;
    for (final branch in _newBranches) {
      branch.dispose();
    }
    setState(() {
      _creating = false;
      _showAdd = false;
      _newName.clear();
      _newInfo.clear();
      _newActivity.clear();
      _newAddress.clear();
      _newBranches.clear();
      _newClientId = null;
      _newServiceId = null;
      _services = const [];
      // A create that landed but whose extra branches were refused is not a
      // success to report quietly: the line above the table says the write
      // failed rather than leaving the person with half a project.
      _createNote = branchRefused ? _t(Pj.writeFailed) : null;
      _message = branchRefused ? _t(Pj.writeFailed) : _t(Pj.created);
    });
    await _refresh();
  }

  Widget _buildAddPanel() => FinancePanel(
    eyebrow: _t(Pj.newProjectEyebrow),
    title: _t(Pj.addProjectTitle),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClientTextField(
          label: _t(Pj.projectName),
          controller: _newName,
          hint: _t(Pj.projectNameHint),
        ),
        const SizedBox(height: DesktopTokens.space20),
        FinanceFormGrid(
          fields: [
            FinanceDropdown<int>(
              label: _t(Pj.client),
              options: {
                0: _t(Pj.chooseClient),
                for (final client in _clients) client.id: client.name,
              },
              value: _newClientId ?? 0,
              onSelected: (value) {
                setState(() => _newClientId = value == 0 ? null : value);
                if (value != 0) unawaited(_loadServices(value));
              },
            ),
            FinanceDropdown<int>(
              label: _t(Pj.service),
              options: {
                0: _newClientId == null
                    ? _t(Pj.chooseClientFirst)
                    : _servicesLoading
                    ? _t(Pj.refreshing)
                    : _t(Pj.service),
                for (final service in _services) service.id: service.name,
              },
              value: _newServiceId ?? 0,
              enabled: _newClientId != null,
              onSelected: (value) =>
                  setState(() => _newServiceId = value == 0 ? null : value),
            ),
          ],
        ),
        const SizedBox(height: DesktopTokens.space20),
        ClientTextField(
          label: _t(Pj.basicInfo),
          controller: _newInfo,
          hint: _t(Pj.basicInfoHint),
          lines: 2,
        ),
        const SizedBox(height: DesktopTokens.space20),
        FinanceFormGrid(
          fields: [
            ClientTextField(
              label: _t(Pj.businessActivity),
              controller: _newActivity,
              hint: _t(Pj.businessActivityHint),
            ),
          ],
        ),
        const SizedBox(height: DesktopTokens.space20),
        ClientTextField(
          label: _t(Pj.mainBranch),
          controller: _newAddress,
          hint: _t(Pj.addressHint),
        ),
        const SizedBox(height: DesktopTokens.space16),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: Text(
            _t(Pj.extraBranches),
            style: const TextStyle(color: DesktopTokens.meta, fontSize: 12.5),
          ),
        ),
        const SizedBox(height: DesktopTokens.space8),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: ClientSmallButton(
            label: _t(Pj.addAnotherBranch),
            onPressed: () => setState(
              () => _newBranches.add(TextEditingController()),
            ),
          ),
        ),
        for (final branch in _newBranches) ...[
          const SizedBox(height: DesktopTokens.space16),
          ClientTextField(
            label: _t(Pj.mainBranch),
            controller: branch,
            hint: _t(Pj.addressHint),
          ),
        ],
        const SizedBox(height: DesktopTokens.space20),
        if (_createNote != null) ...[
          Text(
            _createNote!,
            style: const TextStyle(fontSize: 13, color: DesktopTokens.accent),
          ),
          const SizedBox(height: DesktopTokens.space12),
        ],
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: FinanceButton(
            label: _creating ? _t(Pj.saving) : _t(Pj.save),
            onPressed: _creating || _newClientId == null
                ? null
                : () => unawaited(_create()),
          ),
        ),
      ],
    ),
  );

  Widget _loading() => const Padding(
    padding: EdgeInsets.symmetric(vertical: 48),
    child: Center(
      child: SizedBox(
        width: 22,
        height: 22,
        child: CircularProgressIndicator(strokeWidth: 2),
      ),
    ),
  );

  /// The web's freshness pill: a dot, then "محدّث · متزامن" and the time.
  Widget _freshnessLine(DateTime at) {
    final hour = at.hour % 12 == 0 ? 12 : at.hour % 12;
    final minute = at.minute.toString().padLeft(2, '0');
    final meridiem = _arabic
        ? (at.hour < 12 ? 'ص' : 'م')
        : (at.hour < 12 ? 'AM' : 'PM');
    return Row(
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: const BoxDecoration(
            color: DesktopTokens.accent,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: DesktopTokens.space8),
        Text(
          _arabic
              ? 'محدّث · متزامن $hour:$minute $meridiem'
              : 'Updated · synced $hour:$minute $meridiem',
          style: const TextStyle(
            fontSize: 11.5,
            height: 1.45,
            color: DesktopTokens.accent,
          ),
        ),
      ],
    );
  }

  /// The web's client jump row: a label and one select of every client on the
  /// page's own projects, with "كل العملاء" first.
  Widget _clientFilter(ProjectsListData? data) {
    final clients = <String, String>{'': _t(Pj.allClients)};
    for (final project in data?.projects ?? const <ErpProject>[]) {
      final id = project.clientId;
      if (id == null || clients.containsKey('$id')) continue;
      clients['$id'] = project.clientName;
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        SizedBox(
          width: 280,
          child: FinanceDropdown<String>(
            label: _t(Pj.client),
            options: clients,
            value: _client,
            onSelected: (value) => setState(() => _client = value),
          ),
        ),
      ],
    );
  }

  Widget _body(ProjectsListData data, List<ErpProject> rows) =>
      LayoutBuilder(
        builder: (context, constraints) {
          final table = _table(data, rows);
          final actionCenter = _actionCenter(data);
          if (constraints.maxWidth < 980) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                table,
                const SizedBox(height: DesktopTokens.space16),
                actionCenter,
              ],
            );
          }
          // The web's command-centre layout: the table first in reading order,
          // the action centre beside it at a fixed width.
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: table),
              const SizedBox(width: DesktopTokens.space20),
              SizedBox(width: 330, child: actionCenter),
            ],
          );
        },
      );

  Widget _table(ProjectsListData data, List<ErpProject> rows) => Container(
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(DesktopTokens.radiusCard),
      border: Border.all(color: DesktopTokens.cardRim),
      color: DesktopTokens.raised,
      boxShadow: const [DesktopTokens.cardLift],
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _headerRow(),
        for (final project in rows) ...[
          const Divider(height: 1, color: DesktopTokens.hairline),
          _projectRow(data, project),
        ],
      ],
    ),
  );

  Widget _headerRow() => Padding(
    padding: const EdgeInsets.symmetric(
      horizontal: DesktopTokens.space16,
      vertical: DesktopTokens.space12,
    ),
    child: Row(
      children: [
        _cell(_t(Pj.colProject), flex: 34, header: true),
        _cell(_t(Pj.colClient), flex: 26, header: true),
        _cell(_t(Pj.colOpenTasks), flex: 10, header: true, center: true),
        _cell(_t(Pj.colNextDue), flex: 14, header: true),
        _cell(_t(Pj.colResponsible), flex: 16, header: true),
        _cell(_t(Pj.colActions), flex: 24, header: true),
      ],
    ),
  );

  Widget _projectRow(ProjectsListData data, ErpProject project) {
    final busy = _busyProjectId == project.id;
    final due = data.nextDue(project.id);
    final dueLabel = due == null ? '—' : projectShortDate(due, _arabic);
    final confirming = _confirmDeleteId == project.id;
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: DesktopTokens.space16,
        vertical: DesktopTokens.space12,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            flex: 34,
            child: InkWell(
              onTap: () => widget.onOpen?.call(project.id),
              child: Row(
                children: [
                  ClientAvatar(name: project.name, size: 28),
                  const SizedBox(width: DesktopTokens.space8),
                  Expanded(
                    child: Text(
                      project.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14,
                        height: 1.45,
                        fontWeight: FontWeight.w700,
                        color: DesktopTokens.ink,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          _cell(project.clientName, flex: 26),
          _cell('${data.openCount(project.id)}', flex: 10, center: true),
          _cell(dueLabel, flex: 14),
          // The web's المسؤول cell: the account manager's own name, and
          // "غير مُسند" only when the row has nobody on it.
          _cell(
            project.accountManagerUserId == null
                ? _t(Pj.unassigned)
                : _managerNames[project.accountManagerUserId] ??
                      _t(Pj.unassigned),
            flex: 16,
          ),
          Expanded(
            flex: 24,
            child: confirming
                ? Wrap(
                    spacing: DesktopTokens.space8,
                    runSpacing: DesktopTokens.space8,
                    children: [
                      ClientSmallButton(
                        label: _t(Pj.deleteYes),
                        danger: true,
                        onPressed: busy ? null : () => _delete(project),
                      ),
                      ClientSmallButton(
                        label: _t(Pj.cancel),
                        onPressed: busy
                            ? null
                            : () => setState(() => _confirmDeleteId = null),
                      ),
                    ],
                  )
                : Wrap(
                    spacing: DesktopTokens.space8,
                    runSpacing: DesktopTokens.space8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      ClientSmallButton(
                        label: _t(Pj.edit),
                        onPressed: busy
                            ? null
                            : () => widget.onOpen?.call(project.id),
                      ),
                      ClientSmallButton(
                        label: _t(Pj.archive),
                        onPressed: busy ? null : () => _archive(project),
                      ),
                      Tooltip(
                        message: _t(Pj.deleteProject),
                        child: SizedBox(
                          width: 34,
                          height: 34,
                          child: Material(
                            color: DesktopTokens.accentSoft,
                            borderRadius: BorderRadius.circular(
                              DesktopTokens.radiusSmall,
                            ),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(
                                DesktopTokens.radiusSmall,
                              ),
                              onTap: busy
                                  ? null
                                  : () => setState(
                                      () => _confirmDeleteId = project.id,
                                    ),
                              child: const Icon(
                                Icons.delete_outline,
                                size: 17,
                                color: DesktopTokens.accent,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  Widget _cell(
    String text, {
    required int flex,
    bool header = false,
    bool center = false,
  }) => Expanded(
    flex: flex,
    child: Text(
      text,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      textAlign: center ? TextAlign.center : TextAlign.start,
      style: TextStyle(
        fontSize: header ? 11 : 13,
        height: 1.45,
        fontWeight: header ? FontWeight.w700 : FontWeight.w400,
        color: header ? DesktopTokens.meta : DesktopTokens.secondary,
      ),
    ),
  );

  /// The web's "مركز الإجراءات / ما يحتاج إليك تاليًا" card: one row per project
  /// whose earliest open task is still open, each naming the client, the
  /// project, and the task to continue.
  Widget _actionCenter(ProjectsListData data) {
    final items = <({ErpProject project, ProjectTask task})>[];
    for (final project in data.projects) {
      final task = data.nextAction(project.id);
      if (task != null) items.add((project: project, task: task));
    }
    return FinancePanel(
      eyebrow: _t(Pj.actionCenter),
      title: _t(Pj.whatNeedsYou),
      headingGap: DesktopTokens.space20,
      child: items.isEmpty
          ? Text(
              _t(Pj.noNextAction),
              style: const TextStyle(fontSize: 12.5, color: DesktopTokens.meta),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final item in items)
                  InkWell(
                    onTap: () => widget.onOpen?.call(item.project.id),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${item.project.clientName} · ${item.project.name}',
                            style: const TextStyle(
                              fontSize: 11.5,
                              height: 1.45,
                              fontWeight: FontWeight.w700,
                              color: DesktopTokens.meta,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            Pj.continueTask(item.task.title, _arabic),
                            style: const TextStyle(
                              fontSize: 13,
                              height: 1.5,
                              color: DesktopTokens.ink,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}
