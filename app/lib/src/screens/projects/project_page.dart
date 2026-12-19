// Keep the same Material import as the app until its dependency migrates.
// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:gempire_sync/gempire_sync.dart';

import '../../design/desktop_tokens.dart';
import '../../page_api.dart';
import '../../shell/desktop_shell.dart' show ShellNavigator;
import '../clients/client_widgets.dart';
import '../finance/finance_dropdown.dart';
import '../finance/finance_reader.dart';
import '../finance/finance_widgets.dart';
import 'project_data.dart';
import 'project_strings.dart';

/// One project's own page: `/projects/{id}` on the web.
///
/// The web's page is the reference and this screen carries its ten cards in its
/// order: the header with the client's name, the status and the two buttons;
/// the SLA / next-due strip; the months of the project; then the two columns -
/// the attachments and the timeline on the reading side, and the next action,
/// the linked conversations, the project information, the branches, the status,
/// the billing and the approvals on the other.
///
/// It reads what the web reads, once: the project, its tasks, its plans, its
/// workflows, the audit trail of those workflows, its branches, its rooms, and
/// per task the files and the client approval links. No field is invented for
/// a card the payload does not carry - the cards that need one say so in the
/// report instead.
class ProjectPage extends StatefulWidget {
  const ProjectPage({
    super.key,
    required this.api,
    required this.projectId,
    this.onBack,
    this.onUnauthorized,
  });

  final PageApi api;
  final int projectId;

  /// Returns to the list. The shell owns history, so the page asks it.
  final VoidCallback? onBack;
  final VoidCallback? onUnauthorized;

  @override
  State<ProjectPage> createState() => _ProjectPageState();
}

class _ProjectPageState extends State<ProjectPage> {
  final _reader = FinanceReader<ProjectPageData>();

  final _branchAddress = TextEditingController();
  final _branchContact = TextEditingController();
  final _branchPhone = TextEditingController();
  final _description = TextEditingController();
  final _activity = TextEditingController();
  final _address = TextEditingController();

  bool _editingInfo = false;
  bool _savingInfo = false;
  bool _addingBranch = false;
  bool _addingMonth = false;
  String? _statusChoice;
  int? _monthYear;
  int? _monthNumber;
  String? _message;
  bool _deleteConfirm = false;
  bool _busy = false;

  bool get _arabic => Directionality.of(context) == TextDirection.rtl;
  String _t(Word word) => _arabic ? word.ar : word.en;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  @override
  void didUpdateWidget(covariant ProjectPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (identical(widget.api, oldWidget.api) &&
        widget.projectId == oldWidget.projectId) {
      return;
    }
    _reader.clear();
    _message = null;
    _editingInfo = false;
    _refresh();
  }

  @override
  void dispose() {
    _reader.dispose();
    for (final controller in [
      _branchAddress,
      _branchContact,
      _branchPhone,
      _description,
      _activity,
      _address,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _refresh() async {
    final api = widget.api;
    final id = widget.projectId;
    await _reader.load(() async {
      try {
        final data = await ProjectReads(api).loadPage(id);
        if (data == null) {
          return const ProjectPageData(
            project: ErpProject(id: 0, name: '', clientName: ''),
            tasks: [],
            months: [],
            workflows: [],
            timeline: [],
            attachments: [],
            pendingApprovals: 0,
            branches: [],
            rooms: [],
          );
        }
        return data;
      } on ProjectReadFailure {
        return const ProjectPageData(
          project: ErpProject(id: 0, name: '', clientName: ''),
          tasks: [],
          months: [],
          workflows: [],
          timeline: [],
          attachments: [],
          pendingApprovals: 0,
          branches: [],
          rooms: [],
        );
      }
    });
    if (!mounted || !identical(widget.api, api)) return;
    final data = _reader.value;
    if (data != null && data.project.id != 0) {
      if (!_editingInfo) {
        _description.text = data.project.description ?? '';
        _activity.text = data.project.activity ?? '';
        _address.text = data.project.address ?? '';
      }
      _statusChoice ??= Pj.statusValues.contains(data.project.status)
          ? data.project.status
          : null;
    }
  }

  void _tell(String text) => setState(() => _message = text);

  String _writeFailure(ApiResult result) => switch (result.kind) {
    ApiResultKind.offline => _t(Pj.offlineWrite),
    ApiResultKind.failed when result.status == 403 => _t(Pj.notAllowed),
    _ => _t(Pj.writeFailed),
  };

  Future<void> _applyStatus() async {
    final choice = _statusChoice;
    if (choice == null || _busy) return;
    final api = widget.api;
    setState(() {
      _busy = true;
      _message = null;
    });
    final result = await api.patch(
      '/internal/projects/${widget.projectId}',
      body: {'status': choice},
    );
    if (!mounted || !identical(widget.api, api)) return;
    setState(() => _busy = false);
    _tell(result.ok ? _t(Pj.statusApplied) : _writeFailure(result));
    if (result.ok) await _refresh();
  }

  Future<void> _saveInfo() async {
    if (_savingInfo) return;
    final api = widget.api;
    setState(() {
      _savingInfo = true;
      _message = null;
    });
    final result = await api.patch(
      '/internal/projects/${widget.projectId}',
      body: {
        'description': _blankToNull(_description.text),
        'activity': _blankToNull(_activity.text),
        'address': _blankToNull(_address.text),
      },
    );
    if (!mounted || !identical(widget.api, api)) return;
    setState(() {
      _savingInfo = false;
      if (result.ok) _editingInfo = false;
    });
    _tell(result.ok ? _t(Pj.saved) : _writeFailure(result));
    if (result.ok) await _refresh();
  }

  Future<void> _archive() async {
    if (_busy) return;
    final api = widget.api;
    setState(() {
      _busy = true;
      _message = null;
    });
    final result = await api.post(
      '/internal/projects/${widget.projectId}/archive',
    );
    if (!mounted || !identical(widget.api, api)) return;
    setState(() => _busy = false);
    _tell(result.ok ? _t(Pj.archived) : _writeFailure(result));
    if (result.ok) await _refresh();
  }

  Future<void> _delete() async {
    if (_busy) return;
    final api = widget.api;
    setState(() {
      _busy = true;
      _message = null;
    });
    final result = await api.delete('/internal/projects/${widget.projectId}');
    if (!mounted || !identical(widget.api, api)) return;
    setState(() {
      _busy = false;
      _deleteConfirm = false;
    });
    if (result.ok) {
      _tell(_t(Pj.deleted));
      widget.onBack?.call();
      return;
    }
    _tell(_writeFailure(result));
  }

  Future<void> _addBranch() async {
    final address = _branchAddress.text.trim();
    if (address.isEmpty) {
      _tell(_t(Pj.needAddress));
      return;
    }
    if (_busy) return;
    final api = widget.api;
    setState(() {
      _busy = true;
      _message = null;
    });
    final result = await api.post(
      '/internal/projects/${widget.projectId}/branches',
      body: {
        'address': address,
        'contact_name': _blankToNull(_branchContact.text),
        'phone': _blankToNull(_branchPhone.text),
      },
    );
    if (!mounted || !identical(widget.api, api)) return;
    setState(() {
      _busy = false;
      if (result.ok) _addingBranch = false;
    });
    _tell(result.ok ? _t(Pj.branchAdded) : _writeFailure(result));
    if (result.ok) {
      for (final controller in [_branchAddress, _branchContact, _branchPhone]) {
        controller.clear();
      }
      await _refresh();
    }
  }

  Future<void> _addMonth() async {
    final year = _monthYear;
    final month = _monthNumber;
    if (year == null || month == null) {
      _tell(_t(Pj.needMonth));
      return;
    }
    if (_busy) return;
    final api = widget.api;
    setState(() {
      _busy = true;
      _message = null;
    });
    final result = await api.post(
      '/projects/${widget.projectId}/monthly-plans',
      body: {'period_year': year, 'period_month': month},
    );
    if (!mounted || !identical(widget.api, api)) return;
    setState(() {
      _busy = false;
      if (result.ok) _addingMonth = false;
    });
    _tell(result.ok ? _t(Pj.monthAdded) : _writeFailure(result));
    if (result.ok) await _refresh();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _reader,
    builder: (context, _) {
      final data = _reader.value;
      final loading = _reader.status == FinanceReadStatus.loading;
      if (loading && data == null) {
        return Center(
          child: Text(
            _t(Pj.loadingProject),
            style: const TextStyle(fontSize: 14, color: DesktopTokens.meta),
          ),
        );
      }
      if (data == null || data.project.id == 0) {
        return Center(
          child: FinanceEmptyState(
            eyebrow: _t(Pj.offlineTitle),
            title: _t(Pj.projectFailedTitle),
            description: _t(Pj.loadFailedBody),
          ),
        );
      }
      final project = data.project;
      return LayoutBuilder(
        builder: (context, constraints) {
          final inset = constraints.maxWidth < 640 ? 18.0 : 38.0;
          final narrow = constraints.maxWidth < 1080;
          final mainColumn = Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _attachmentsCard(data),
              const SizedBox(height: DesktopTokens.space16),
              _timelineCard(data),
            ],
          );
          final sideColumn = Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _nextActionCard(data),
              const SizedBox(height: DesktopTokens.space16),
              _conversationsCard(data),
              const SizedBox(height: DesktopTokens.space16),
              _infoCard(data),
              const SizedBox(height: DesktopTokens.space16),
              _branchesCard(data),
              const SizedBox(height: DesktopTokens.space16),
              _statusCard(project),
              const SizedBox(height: DesktopTokens.space16),
              _billingCard(),
              const SizedBox(height: DesktopTokens.space16),
              _approvalsCard(data),
            ],
          );
          return SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(inset, 34, inset, 49),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _header(project, loading),
                const SizedBox(height: DesktopTokens.space20),
                _slaStrip(data),
                const SizedBox(height: DesktopTokens.space16),
                _monthsCard(data),
                const SizedBox(height: DesktopTokens.space16),
                if (_message != null) ...[
                  Text(
                    _message!,
                    style: const TextStyle(
                      fontSize: 13,
                      color: DesktopTokens.accent,
                    ),
                  ),
                  const SizedBox(height: DesktopTokens.space12),
                ],
                if (narrow)
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      mainColumn,
                      const SizedBox(height: DesktopTokens.space16),
                      sideColumn,
                    ],
                  )
                else
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: mainColumn),
                      const SizedBox(width: DesktopTokens.space20),
                      SizedBox(width: 380, child: sideColumn),
                    ],
                  ),
              ],
            ),
          );
        },
      );
    },
  );

  /// The web's workspace header: the avatar with its initials, the client's
  /// name over the project's name, the status tag under it, and the two
  /// buttons at the far end.
  Widget _header(ErpProject project, bool loading) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      ClientAvatar(name: project.name, size: 56),
      const SizedBox(width: DesktopTokens.space16),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (project.clientName.isNotEmpty)
              Text(
                project.clientName,
                style: const TextStyle(
                  fontSize: 12,
                  height: 1.45,
                  fontWeight: FontWeight.w700,
                  color: DesktopTokens.accent,
                ),
              ),
            const SizedBox(height: 4),
            Text(
              project.name,
              style: const TextStyle(
                fontSize: 24,
                height: 1.35,
                fontWeight: FontWeight.w800,
                color: DesktopTokens.ink,
              ),
            ),
            const SizedBox(height: 6),
            ClientChip(project.status),
          ],
        ),
      ),
      const SizedBox(width: DesktopTokens.space16),
      Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          FinanceButton(
            label: loading ? _t(Pj.refreshing) : _t(Pj.refresh),
            onPressed: loading ? null : _refresh,
          ),
          const SizedBox(width: DesktopTokens.space8),
          FinanceButton(
            label: _t(Pj.backToProjects),
            onPressed: widget.onBack,
          ),
        ],
      ),
    ],
  );

  /// The SLA / next-due strip under the header: two facts on one surface.
  Widget _slaStrip(ProjectPageData data) {
    DateTime? due;
    for (final task in data.tasks) {
      if (!task.isOpen || task.dueDate == null) continue;
      if (due == null || task.dueDate!.isBefore(due)) due = task.dueDate;
    }
    return FinanceSurface(
      child: Row(
        children: [
          Expanded(
            child: ClientFact(
              label: _t(Pj.sla),
              value: _t(Pj.notTracked),
            ),
          ),
          Expanded(
            child: ClientFact(
              label: _t(Pj.nextDue),
              value: due == null ? '—' : projectShortDate(due, _arabic),
            ),
          ),
        ],
      ),
    );
  }

  /// "شهور المشروع": every plan the project carries, each with its post count
  /// and its status, and the web's "+ إضافة شهر" beside the heading.
  Widget _monthsCard(ProjectPageData data) => FinancePanel(
    eyebrow: _t(Pj.months),
    title: _t(Pj.projectMonths),
    headingGap: DesktopTokens.space20,
    trailing: FinanceButton(
      label: _t(Pj.addMonth),
      onPressed: () => setState(() => _addingMonth = !_addingMonth),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_addingMonth) ...[
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              SizedBox(
                width: 160,
                child: FinanceDropdown<int>(
                  label: _t(Pj.months),
                  options: {
                    for (var year = 2025; year <= 2028; year++) year: '$year',
                  },
                  value: _monthYear,
                  onSelected: (value) => setState(() => _monthYear = value),
                ),
              ),
              const SizedBox(width: DesktopTokens.space12),
              SizedBox(
                width: 180,
                child: FinanceDropdown<int>(
                  label: _t(Pj.addMonth),
                  options: {
                    for (var month = 1; month <= 12; month++)
                      month: Pj.monthNames[month - 1],
                  },
                  value: _monthNumber,
                  onSelected: (value) => setState(() => _monthNumber = value),
                ),
              ),
              const SizedBox(width: DesktopTokens.space12),
              FinanceButton(
                label: _t(Pj.save),
                onPressed: _busy ? null : _addMonth,
              ),
            ],
          ),
          const SizedBox(height: DesktopTokens.space20),
        ],
        if (data.months.isEmpty)
          Text(
            _arabic
                ? 'مفيش شهور للمشروع ده بعد.'
                : 'This project has no months yet.',
            style: const TextStyle(fontSize: 12.5, color: DesktopTokens.meta),
          )
        else
          Wrap(
            spacing: DesktopTokens.space16,
            runSpacing: DesktopTokens.space16,
            children: [
              for (final month in data.months)
                _monthCard(month, data.postsIn(month)),
            ],
          ),
      ],
    ),
  );

  Widget _monthCard(ProjectMonth month, int posts) => Container(
    width: 230,
    padding: const EdgeInsets.all(DesktopTokens.space16),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(DesktopTokens.radiusSmall),
      border: Border.all(color: DesktopTokens.hairline),
      color: DesktopTokens.raised,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          Pj.monthLabel(month.year, month.month),
          style: const TextStyle(
            fontSize: 14,
            height: 1.45,
            fontWeight: FontWeight.w700,
            color: DesktopTokens.ink,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          Pj.monthMeta(posts, Pj.planStatus(month.status, _arabic), _arabic),
          style: const TextStyle(
            fontSize: 11.5,
            height: 1.45,
            color: DesktopTokens.meta,
          ),
        ),
      ],
    ),
  );

  /// "المرفقات": one card per file uploaded on the project's tasks, titled with
  /// the task it came from, as the web titles it.
  Widget _attachmentsCard(ProjectPageData data) => FinancePanel(
    eyebrow: _t(Pj.filesAndContent),
    title: _t(Pj.attachments),
    headingGap: DesktopTokens.space20,
    trailing: ClientChip(Pj.filesBadge(data.attachments.length, _arabic)),
    child: data.attachments.isEmpty
        ? Text(
            _t(Pj.noAttachments),
            style: const TextStyle(fontSize: 12.5, color: DesktopTokens.meta),
          )
        : Wrap(
            spacing: DesktopTokens.space16,
            runSpacing: DesktopTokens.space16,
            children: [
              for (final file in data.attachments)
                Container(
                  width: 230,
                  padding: const EdgeInsets.all(DesktopTokens.space16),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(
                      DesktopTokens.radiusSmall,
                    ),
                    border: Border.all(color: DesktopTokens.hairline),
                    color: DesktopTokens.raised,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ClientChip(_t(Pj.fileKind)),
                      const SizedBox(height: 8),
                      Text(
                        file.taskTitle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13.5,
                          height: 1.5,
                          fontWeight: FontWeight.w700,
                          color: DesktopTokens.ink,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _fileMeta(file),
                        style: const TextStyle(
                          fontSize: 11.5,
                          height: 1.45,
                          color: DesktopTokens.meta,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
  );

  /// "User #4 · 16 ديسمبر" - the web's own line under a file's name.
  String _fileMeta(ProjectAttachment file) {
    final who = file.uploadedByUserId == null
        ? ''
        : 'User #${file.uploadedByUserId}';
    final at = file.uploadedAt;
    final when = at == null ? '' : projectShortDate(at, _arabic);
    if (who.isEmpty) return when;
    if (when.isEmpty) return who;
    return '$who · $when';
  }

  /// "الجدول الزمني": the audit trail of the project's workflows, newest first,
  /// each row saying when, what, and which internal user did it.
  Widget _timelineCard(ProjectPageData data) => FinancePanel(
    eyebrow: _t(Pj.accountability),
    title: _t(Pj.timeline),
    headingGap: DesktopTokens.space20,
    trailing: ClientChip(Pj.eventsBadge(data.timeline.length, _arabic)),
    child: data.timeline.isEmpty
        ? Text(
            _t(Pj.noEvents),
            style: const TextStyle(fontSize: 12.5, color: DesktopTokens.meta),
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < data.timeline.length; i++) ...[
                if (i > 0) const Divider(height: 1, color: DesktopTokens.hairline),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 9),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: 120,
                        child: Text(
                          _eventWhen(data.timeline[i]),
                          style: const TextStyle(
                            fontSize: 11.5,
                            height: 1.45,
                            color: DesktopTokens.meta,
                          ),
                        ),
                      ),
                      const SizedBox(width: DesktopTokens.space12),
                      Expanded(
                        child: Text(
                          data.timeline[i].label,
                          style: const TextStyle(
                            fontSize: 13,
                            height: 1.5,
                            color: DesktopTokens.ink,
                          ),
                        ),
                      ),
                      const SizedBox(width: DesktopTokens.space12),
                      Text(
                        data.timeline[i].actorUserId == null
                            ? ''
                            : 'Internal user #${data.timeline[i].actorUserId}',
                        style: const TextStyle(
                          fontSize: 11.5,
                          height: 1.45,
                          color: DesktopTokens.meta,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
  );

  /// The web's own stamp: "ديسمبر 17, P" - the month, the day, and the first
  /// letter of AM or PM, which is exactly what the web prints.
  String _eventWhen(TimelineEvent event) {
    final at = event.at;
    if (at == null) return '';
    const arabicMonths = [
      'يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو',
      'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر',
    ];
    const englishMonths = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    final month = _arabic
        ? arabicMonths[at.month - 1]
        : englishMonths[at.month - 1];
    final meridiem = at.hour < 12 ? 'A' : 'P';
    return '$month ${at.day}, $meridiem';
  }

  /// "الإجراء التالي": the earliest open task, said the way the web says it.
  Widget _nextActionCard(ProjectPageData data) {
    final task = data.nextAction;
    return FinancePanel(
      eyebrow: _t(Pj.actionCenter),
      title: _t(Pj.nextAction),
      headingGap: DesktopTokens.space20,
      child: task == null
          ? Text(
              _t(Pj.noNextAction),
              style: const TextStyle(fontSize: 12.5, color: DesktopTokens.meta),
            )
          : Container(
              padding: const EdgeInsets.all(DesktopTokens.space12),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(DesktopTokens.radiusSmall),
                border: Border.all(color: DesktopTokens.accent),
                color: DesktopTokens.accentSoft,
              ),
              child: Text(
                Pj.continueTask(task.title, _arabic),
                style: const TextStyle(
                  fontSize: 13,
                  height: 1.5,
                  color: DesktopTokens.ink,
                ),
              ),
            ),
    );
  }

  /// "المحادثات المرتبطة": the project's rooms, or the web's own sentence when
  /// it has none, with the door into the communication centre.
  Widget _conversationsCard(ProjectPageData data) => FinancePanel(
    eyebrow: _t(Pj.communication),
    title: _t(Pj.linkedConversations),
    headingGap: DesktopTokens.space20,
    trailing: ClientChip('${data.rooms.length}'),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (data.rooms.isEmpty)
          Text(
            _t(Pj.noConversation),
            style: const TextStyle(fontSize: 12.5, color: DesktopTokens.meta),
          )
        else
          for (final room in data.rooms)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(
                room.title,
                style: const TextStyle(
                  fontSize: 13,
                  height: 1.5,
                  color: DesktopTokens.ink,
                ),
              ),
            ),
        const SizedBox(height: DesktopTokens.space12),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: ClientSmallButton(
            label: _t(Pj.openCommCenter),
            onPressed: () =>
                ShellNavigator.maybeOf(context)?.open('/communications'),
          ),
        ),
      ],
    ),
  );

  /// "معلومات المشروع": the three fields the web prints, and its own sentence
  /// when all three are empty. "تعديل" turns them into a form saved by PATCH.
  Widget _infoCard(ProjectPageData data) => FinancePanel(
    eyebrow: _t(Pj.profile),
    title: _t(Pj.projectInformation),
    headingGap: DesktopTokens.space20,
    trailing: ClientSmallButton(
      label: _t(Pj.edit),
      onPressed: () => setState(() => _editingInfo = !_editingInfo),
    ),
    child: _editingInfo
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ClientTextField(
                label: _t(Pj.activityColon),
                controller: _activity,
              ),
              const SizedBox(height: DesktopTokens.space12),
              ClientTextField(label: _t(Pj.addressColon), controller: _address),
              const SizedBox(height: DesktopTokens.space12),
              ClientTextField(
                label: _t(Pj.projectInformation),
                controller: _description,
                lines: 2,
              ),
              const SizedBox(height: DesktopTokens.space12),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: FinanceButton(
                  label: _savingInfo ? _t(Pj.saving) : _t(Pj.save),
                  onPressed: _savingInfo ? null : _saveInfo,
                ),
              ),
            ],
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (data.project.hasNoBasicInfo)
                Text(
                  _t(Pj.noBasicInfo),
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: DesktopTokens.meta,
                  ),
                )
              else if ((data.project.description ?? '').isNotEmpty)
                Text(
                  data.project.description!,
                  style: const TextStyle(
                    fontSize: 13,
                    height: 1.5,
                    color: DesktopTokens.ink,
                  ),
                ),
              const SizedBox(height: DesktopTokens.space8),
              _factLine(
                _t(Pj.activityColon),
                data.project.activity?.isNotEmpty == true
                    ? data.project.activity!
                    : '—',
              ),
              const SizedBox(height: 4),
              _factLine(
                _t(Pj.addressColon),
                data.project.address?.isNotEmpty == true
                    ? data.project.address!
                    : '—',
              ),
            ],
          ),
  );

  Widget _factLine(String label, String value) => Text.rich(
    TextSpan(
      children: [
        TextSpan(
          text: '$label ',
          style: const TextStyle(
            fontSize: 12.5,
            height: 1.5,
            fontWeight: FontWeight.w700,
            color: DesktopTokens.secondary,
          ),
        ),
        TextSpan(
          text: value,
          style: const TextStyle(
            fontSize: 12.5,
            height: 1.5,
            color: DesktopTokens.meta,
          ),
        ),
      ],
    ),
  );

  /// "الفروع": the project's branches, or the web's sentence when it has none,
  /// with the address / contact / phone form and "إضافة فرع" under it.
  Widget _branchesCard(ProjectPageData data) => FinancePanel(
    eyebrow: _t(Pj.locations),
    title: _t(Pj.branches),
    headingGap: DesktopTokens.space20,
    trailing: ClientChip('${data.branches.length}'),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (data.branches.isEmpty)
          Text(
            _t(Pj.noBranches),
            style: const TextStyle(fontSize: 12.5, color: DesktopTokens.meta),
          )
        else
          for (final branch in data.branches)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(
                [
                  branch.address ?? '',
                  branch.contactName ?? '',
                  branch.phone ?? '',
                ].where((part) => part.isNotEmpty).join(' · '),
                style: const TextStyle(
                  fontSize: 13,
                  height: 1.5,
                  color: DesktopTokens.ink,
                ),
              ),
            ),
        const SizedBox(height: DesktopTokens.space12),
        if (_addingBranch) ...[
          ClientTextField(label: _t(Pj.address), controller: _branchAddress),
          const SizedBox(height: DesktopTokens.space12),
          ClientTextField(
            label: _t(Pj.contactName),
            controller: _branchContact,
          ),
          const SizedBox(height: DesktopTokens.space12),
          ClientTextField(
            label: _t(Pj.phone),
            controller: _branchPhone,
            ltr: true,
          ),
          const SizedBox(height: DesktopTokens.space12),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: FinanceButton(
              label: _t(Pj.addBranch),
              onPressed: _busy ? null : _addBranch,
            ),
          ),
        ] else
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: ClientSmallButton(
              label: _t(Pj.addBranch),
              onPressed: () => setState(() => _addingBranch = true),
            ),
          ),
      ],
    ),
  );

  /// "الحالة": the sentence, the three values, "تطبيق الحالة", and the two
  /// destructive buttons under it.
  Widget _statusCard(ErpProject project) => FinancePanel(
    eyebrow: _t(Pj.status),
    title: _t(Pj.status),
    headingGap: DesktopTokens.space16,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          _t(Pj.statusHelp),
          style: const TextStyle(fontSize: 12.5, color: DesktopTokens.meta),
        ),
        const SizedBox(height: DesktopTokens.space16),
        FinanceDropdown<String>(
          label: _t(Pj.setStatus),
          options: {
            for (final value in Pj.statusValues) value: value,
          },
          value: _statusChoice ?? project.status,
          onSelected: (value) => setState(() => _statusChoice = value),
        ),
        const SizedBox(height: DesktopTokens.space16),
        Wrap(
          spacing: DesktopTokens.space8,
          runSpacing: DesktopTokens.space8,
          children: [
            ClientSmallButton(
              label: _t(Pj.applyStatus),
              onPressed: _busy ? null : _applyStatus,
            ),
            ClientSmallButton(
              label: _t(Pj.archiveSoft),
              onPressed: _busy ? null : _archive,
            ),
          ],
        ),
        const SizedBox(height: DesktopTokens.space12),
        if (_deleteConfirm)
          Wrap(
            spacing: DesktopTokens.space8,
            runSpacing: DesktopTokens.space8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                _t(Pj.deleteConfirmBody),
                style: const TextStyle(
                  fontSize: 12,
                  color: DesktopTokens.meta,
                ),
              ),
              ClientSmallButton(
                label: _t(Pj.deleteYes),
                danger: true,
                onPressed: _busy ? null : _delete,
              ),
              ClientSmallButton(
                label: _t(Pj.cancel),
                onPressed: _busy
                    ? null
                    : () => setState(() => _deleteConfirm = false),
              ),
            ],
          )
        else
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: ClientSmallButton(
              label: _t(Pj.deleteForever),
              danger: true,
              onPressed: () => setState(() => _deleteConfirm = true),
            ),
          ),
      ],
    ),
  );

  /// "الفوترة": the web's sentence and the door into the billing screen, which
  /// this build has no page for yet, so the door says so.
  Widget _billingCard() => FinancePanel(
    eyebrow: _t(Pj.billing),
    title: _t(Pj.billing),
    headingGap: DesktopTokens.space16,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          _t(Pj.billingHelp),
          style: const TextStyle(fontSize: 12.5, color: DesktopTokens.meta),
        ),
        const SizedBox(height: DesktopTokens.space12),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: ClientSmallButton(
            label: _t(Pj.openBilling),
            onPressed: () => _tell(
              _arabic
                  ? 'إعدادات الفوترة لسه مش على الديسكتوب. بتتفتح من الويب.'
                  : 'Billing configuration is not on the desktop yet. It opens '
                        'on the web.',
            ),
          ),
        ),
      ],
    ),
  );

  /// "الاعتمادات": how many client approval links on this project's tasks are
  /// still waiting for a decision.
  Widget _approvalsCard(ProjectPageData data) => FinancePanel(
    eyebrow: _t(Pj.approvals),
    title: Pj.pendingCount(data.pendingApprovals, _arabic),
    headingGap: DesktopTokens.space16,
    child: Text(
      _t(Pj.approvalsHelp),
      style: const TextStyle(fontSize: 12.5, color: DesktopTokens.meta),
    ),
  );
}

String? _blankToNull(String value) {
  final trimmed = value.trim();
  return trimmed.isEmpty ? null : trimmed;
}
