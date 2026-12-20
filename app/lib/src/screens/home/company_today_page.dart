// Keep Material aligned with the application dependency.
// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:gempire_sync/gempire_sync.dart';

import '../../app_state.dart';
import '../../design/desktop_tokens.dart';
import '../../page_api.dart';
import '../finance/finance_widgets.dart';
import '../hr/hr_data.dart';
import '../hr/hr_widgets.dart';
import '../../shell/workspace_chrome.dart';
import 'feed_actions.dart';

/// The Home page: the web's "/" (لوحة التحكم), card for card.
///
/// The browser draws thirteen cards in one column, and this page draws the same
/// thirteen in the same order, from the same endpoints, with the same words:
///
///  1. the quick-access tiles (الوصول السريع), four tiles and the add tile
///  2. the attendance punch (بصمة الحضور)
///  3. the merged My Work tiles (نشط / متأخرة / مستحق اليوم / الاعتمادات)
///  4. the work-station tile (ورك ستيشن)
///  5. the company-today tile (الشركة النهارده)
///  6. next up (القادم)
///  7. who is online (أونلاين دلوقتي)
///  8. everything the system recorded (كل اللي سجّله النظام)
///  9. the company totals and the three charts (على مستوى الشركة)
/// 10. what needs you (يحتاجك), with the approvals log inside it
/// 11. the connection (الاتصال)
/// 12. the records held on this machine (السجلات المخزَّنة مؤقتًا)
/// 13. the exceptions (الاستثناءات)
///
/// Two numbers on the web are the *browser's* own: the cached-record count and
/// the mode label. The count here is this machine's mirror across the nine
/// domains the sync protocol pulls, which is what the card means on a PC.
///
/// The tile the web points at /company-today is broken there (that route 404s
/// inside the web app itself), so it opens this screen instead of copying a
/// dead link.
class CompanyTodayPage extends StatefulWidget {
  const CompanyTodayPage({
    super.key,
    required this.app,
    required this.api,
    required this.onOpen,
    this.now,
  });

  final AppState app;
  final PageApi api;

  /// A tile that opens another page asks the shell for the route, so the rail's
  /// own selection moves with it.
  final ValueChanged<String> onOpen;

  /// The clock, injectable so a test can pin the day the greeting names.
  final DateTime Function()? now;

  @override
  State<CompanyTodayPage> createState() => _CompanyTodayPageState();
}

/// The nine domains the sync protocol pulls, which is what "all domains" means
/// on the cached-records card.
/// The web's own word for a project status. Only the one the live data carried
/// today is here: anything else keeps the server's word rather than inventing
/// a translation the web does not print.
const _projectStatusAr = <String, String>{
  'Active': 'نشط',
};

const _mirrorTypes = <String>[
  'employee',
  'client',
  'service',
  'project',
  'monthly_plan',
  'workflow',
  'stage',
  'task',
  'notification',
];

class _CompanyTodayPageState extends State<CompanyTodayPage> {
  bool _loading = true;
  String? _error;

  List<_Person> _people = const [];
  List<_FeedRow> _feed = const [];
  int _unseen = 0;
  List<_TaskRow> _tasks = const [];
  List<Map<String, dynamic>> _approvals = const [];
  int _pendingApprovals = 0;
  AttendanceToday? _today;
  int? _clients;
  List<_ProjectRow> _projects = const [];
  Map<String, int> _stageCounts = const <String, int>{};
  Map<String, int> _publishCounts = const <String, int>{};
  List<_ExceptionRow> _exceptions = const [];
  int? _cachedRecords;

  PageApi get _api => widget.api;
  int? get _myId => widget.app.account?['user_id'] as int?;
  DateTime get _clock => (widget.now ?? DateTime.now)();
  bool get _arabic => Directionality.of(context) == TextDirection.rtl;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void didUpdateWidget(covariant CompanyTodayPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.api, widget.api)) unawaited(_load());
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final api = _api;
    final answers = await Future.wait([
      api.get('/internal/presence/now'),
      api.get('/owner-feed', query: const {'limit': '40'}),
      api.get('/internal/tasks', query: const {'page_size': '100'}),
      api.get('/task-approvals/actionable'),
      api.get('/task-approvals',
          query: const {'page': '1', 'page_size': '1', 'status': 'pending'}),
      api.get('/attendance/today'),
      api.get('/internal/clients', query: const {'page_size': '1'}),
      api.get('/internal/projects', query: const {'page_size': '100'}),
      api.get('/assignment-exceptions', query: const {'resolved': 'false'}),
    ]);
    if (!mounted || !identical(api, widget.api)) return;

    final presence = answers[0];
    final feed = answers[1];
    final tasks = answers[2];
    final actionable = answers[3];
    final approvals = answers[4];
    final attendance = answers[5];
    final clients = answers[6];
    final projects = answers[7];
    final exceptions = answers[8];

    final taskRows = <_TaskRow>[
      for (final row in _rows(tasks)) _TaskRow.fromJson(row),
    ];
    final projectRows = <_ProjectRow>[
      for (final row in _rows(projects)) _ProjectRow.fromJson(row),
    ];
    final feedBody = feed.map;

    setState(() {
      _people = [
        for (final row in _list(presence.json)) _Person.fromJson(row),
      ];
      _feed = [
        for (final row in _list(feedBody?['items'])) _FeedRow.fromJson(row),
      ];
      _unseen = _intOrNull(feedBody?['unseen_count']) ?? 0;
      _tasks = taskRows;
      _approvals = [
        for (final row in _list(actionable.json)) row,
      ];
      _pendingApprovals =
          _intOrNull(approvals.map?['total']) ?? _approvals.length;
      _today = AttendanceToday.fromJson(attendance.json);
      _clients = _intOrNull(clients.map?['total']);
      _projects = projectRows;
      _exceptions = [
        for (final row in _anyRows(exceptions)) _ExceptionRow.fromJson(row),
      ];
      _loading = false;
      _error = _readFailed([presence, feed, tasks, attendance, projects])
          ? 'مش قادرين نقرأ الصفحة الرئيسية دلوقتي.'
          : null;
    });

    // The two charts that need the ids of the rows above them. An empty id list
    // is a request the server refuses, so it is never sent.
    final taskIds = [for (final t in taskRows) t.id].join(',');
    final projectIds = [for (final p in projectRows) p.id].join(',');
    final chartAnswers = await Future.wait([
      if (taskIds.isNotEmpty)
        api.get('/task-work-states', query: {'task_ids': taskIds})
      else
        Future.value(const ApiResult.ok(<dynamic>[])),
      if (projectIds.isNotEmpty)
        api.get('/projects/workflows/by-ids', query: {'project_ids': projectIds})
      else
        Future.value(const ApiResult.ok(<dynamic>[])),
    ]);
    if (!mounted || !identical(api, widget.api)) return;

    final stages = <String, int>{};
    for (final row in _list(chartAnswers[0].json)) {
      final key = _str(row['stage_status']);
      if (key.isEmpty) continue;
      stages[key] = (stages[key] ?? 0) + 1;
    }
    // The publishing path counts the posts the board draws: a workflow that
    // belongs to a monthly plan, not cancelled, not purged. A workflow with no
    // plan is a post the board never shows, and the web leaves it out too -
    // that is the one row that separates its 15 from the 16 a plain count of
    // In Progress workflows gives on the same payload.
    final publishing = <String, int>{};
    for (final row in _list(chartAnswers[1].json)) {
      if (_bool(row['is_purged'])) continue;
      if (_intOrNull(row['monthly_plan_id']) == null) continue;
      final key = _str(row['status']);
      if (key.isEmpty || key == 'Cancelled') continue;
      publishing[key] = (publishing[key] ?? 0) + 1;
    }
    setState(() {
      _stageCounts = stages;
      _publishCounts = publishing;
    });

    await _countCached();
  }

  /// How many records this machine holds, across every domain it mirrors. Null
  /// when there is no local file open, which the card draws as a dash rather
  /// than as a zero it cannot vouch for.
  Future<void> _countCached() async {
    final store = widget.app.store;
    if (store == null) {
      if (mounted) setState(() => _cachedRecords = null);
      return;
    }
    var total = 0;
    for (final type in _mirrorTypes) {
      total += store.entitiesOfType(type).length;
    }
    if (mounted) setState(() => _cachedRecords = total);
  }

  bool _readFailed(List<ApiResult> answers) => answers.any(
        (a) =>
            a.kind == ApiResultKind.unauthorized ||
            a.kind == ApiResultKind.failed,
      );

  /// The one write on this page, asked for the way the attendance page asks:
  /// confirm first, and collect the office code when the office has one.
  Future<void> _punch() async {
    final today = _today;
    final code = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: DesktopTokens.raised,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(DesktopTokens.radiusSheet),
        ),
        title: Text(
          _t('تأكيد تسجيل حضورك دلوقتي؟', 'Record your check-in now?'),
          style: const TextStyle(
            color: DesktopTokens.ink,
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            HrNote(
              _t(
                'البصمة بتتسجل بالوقت الحالي ومكانك على شبكة المكتب. مش هينفع تترجع بعد كده.',
                'The punch records the current time from the office network. It cannot be undone.',
              ),
              size: 14,
            ),
            if (today?.officeCodeRequired == true) ...[
              const SizedBox(height: DesktopTokens.space16),
              TextField(
                controller: code,
                keyboardType: TextInputType.number,
                autofocus: true,
                style: const TextStyle(color: DesktopTokens.ink),
                decoration: const InputDecoration(
                  labelText: 'كود المكتب',
                  hintText: 'الكود اللي على شاشة المكتب',
                ),
              ),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(_t('إلغاء', 'Cancel')),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: DesktopTokens.accent,
              foregroundColor: DesktopTokens.onAccent,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: Text(_t('أيوه، أكد', 'Yes, confirm')),
          ),
        ],
      ),
    );
    final officeCode = code.text.trim();
    code.dispose();
    if (confirmed != true || !mounted) return;
    await widget.app.punch(
      checkIn: true,
      officeCode: officeCode.isEmpty ? null : officeCode,
    );
    if (!mounted) return;
    await _load();
  }

  String _t(String ar, String en) => _arabic ? ar : en;

  @override
  Widget build(BuildContext context) {
    final now = _clock;
    final name = widget.app.userName;
    final greeting = now.hour < 12
        ? _t('صباح الخير، ', 'Good morning, ')
        : _t('مساء الخير، ', 'Good evening, ');

    return Material(
      color: DesktopTokens.canvas,
      child: FinancePageBody(
        eyebrow: _t('وضع تنفيذي', 'Executive mode'),
        title: '$greeting$name.',
        description: _t('الإشارة لا الضجيج.', 'Signal, not noise.'),
        refreshLabel: _t('تحديث', 'Refresh'),
        onRefresh: () => unawaited(_load()),
        headingAction: _DateBlock(
          date: _longDate(now),
          // Nothing was read means nothing to say: a dash, not "he has not
          // punched". The label only speaks once today's record has arrived.
          punch: _today == null
              ? '—'
              : _today!.record == null
              ? _t('البصمة متسجلتش', 'Not punched yet')
              : _t('البصمة اتسجلت', 'Punched'),
        ),
        children: [
          if (_loading && _people.isEmpty && _tasks.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 40),
              child: Center(
                child: CircularProgressIndicator(color: DesktopTokens.accent),
              ),
            )
          else ...[
            if (_error != null) ...[
              HrStrip(
                text: _error!,
                color: DesktopTokens.warning,
                icon: Icons.error_outline,
              ),
              const SizedBox(height: DesktopTokens.space20),
            ],
            _quickAccess(),
            const SizedBox(height: DesktopTokens.space20),
            _punchCard(),
            const SizedBox(height: DesktopTokens.space20),
            _personal(),
            const SizedBox(height: DesktopTokens.space20),
            _presence(),
            const SizedBox(height: DesktopTokens.space20),
            _activity(),
            const SizedBox(height: DesktopTokens.space20),
            _company(),
            const SizedBox(height: DesktopTokens.space20),
            _needsYou(),
            const SizedBox(height: DesktopTokens.space20),
            _homeViews(),
            const SizedBox(height: DesktopTokens.space12),
            Text(
              _t(
                'يعرض الوضع التنفيذي الإجماليات الرئيسية والاستثناءات فقط. انتقل إلى البيانات أو التحليلات للاطلاع على التفصيل الكامل للمجال — لا شيء هنا مخفي عنك، بل مُخفَّف الإبراز افتراضيًا فقط.',
                'Executive mode shows the headline totals and the exceptions only. Open the data or the analytics for the full breakdown of a domain: nothing here is hidden from you, only toned down by default.',
              ),
              style: const TextStyle(
                color: DesktopTokens.meta,
                fontSize: 12.5,
                height: 1.6,
              ),
            ),
          ],
        ],
      ),
    );
  }

  // ---------------------------------------------------------------- cards --

  /// 1. The quick-access tiles. The web's four routes are /work-station,
  /// /my-work, /projects and /my-card; this build has a screen for the last
  /// one only, and a tile without a page behind it is drawn without a press -
  /// the same rule the human-resources hub follows.
  Widget _quickAccess() {
    final tiles = <Widget>[
      _QuickTile(
        label: _t('نظرة عامة', 'Overview'),
        icon: 'dashboard',
        onPressed: null,
      ),
      _QuickTile(
        label: _t('عملي', 'My work'),
        icon: 'my-work',
        onPressed: null,
      ),
      _QuickTile(
        label: _t('المشاريع', 'Projects'),
        icon: 'projects',
        onPressed: null,
      ),
      _QuickTile(
        label: _t('كارت الموظف', 'Employee card'),
        icon: 'my-card',
        onPressed: () => widget.onOpen('/my-card'),
      ),
      _QuickTile(
        label: _t('إضافة', 'Add'),
        icon: null,
        onPressed: null,
      ),
    ];
    return FinancePanel(
      eyebrow: _t('اختصاراتك', 'Your shortcuts'),
      title: _t('الوصول السريع', 'Quick access'),
      trailing: FinanceButton(
        label: _t('تخصيص', 'Customize'),
        onPressed: null,
      ),
      headingGap: DesktopTokens.space24,
      child: Wrap(
        spacing: DesktopTokens.space20,
        runSpacing: DesktopTokens.space16,
        alignment: WrapAlignment.end,
        children: tiles,
      ),
    );
  }

  /// 2. The punch. The web's card is a working check-in, so this one is too:
  /// the same confirm, the same office code, the same write the attendance page
  /// performs. The muted link under it opens the attendance page itself.
  Widget _punchCard() {
    final record = _today?.record;
    final arrival = record?.checkInLocal;
    final label = _t('تسجيل حضور', 'Check in');
    final canPunch = widget.app.online && record == null;
    return HrPanel(
      title: _t('بصمة الحضور', 'Attendance punch'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text(
                _t('الحضور:', 'Check-in:'),
                style: const TextStyle(
                  color: DesktopTokens.secondary,
                  fontSize: 14,
                  height: 1.5,
                ),
              ),
              const SizedBox(width: DesktopTokens.space8),
              // The stamp is a Latin time, so it is laid out left to right on
              // its own: inside the Arabic sentence a bare `--` would jump to
              // the wrong end of the line.
              Text(
                arrival ?? '--',
                textDirection: TextDirection.ltr,
                style: const TextStyle(
                  color: DesktopTokens.ink,
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  height: 1.5,
                ),
              ),
              const Spacer(),
              if (record != null)
                HrSpanText(
                  checkIn: record.checkInLocal,
                  checkOut: record.checkOutLocal,
                  size: 15,
                ),
            ],
          ),
          const SizedBox(height: DesktopTokens.space16),
          HrGoldButton(
            label: label,
            expand: true,
            height: 52,
            onPressed: canPunch ? () => unawaited(_punch()) : null,
          ),
          const SizedBox(height: DesktopTokens.space12),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton(
              onPressed: () => widget.onOpen('/attendance'),
              style: TextButton.styleFrom(
                foregroundColor: DesktopTokens.meta,
                padding: EdgeInsets.zero,
                minimumSize: const Size(0, 32),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: Text(
                _t('افتح بصمة الحضور', 'Open the punch card'),
                style: const TextStyle(fontSize: 13, height: 1.5),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// 3-6. The merged My Work tiles, the two board tiles and what is next up.
  Widget _personal() {
    final mine = [
      for (final task in _tasks)
        if (task.isMine(_myId)) task,
    ];
    final active = [
      for (final task in mine)
        if (task.isActive) task,
    ];
    final overdue = [
      for (final task in active)
        if (task.isOverdue(_clock)) task,
    ];
    final dueToday = [
      for (final task in active)
        if (task.isDueToday(_clock)) task,
    ];
    final upcoming = [
      for (final task in active) task,
    ]..sort(_TaskRow.byDueDate);
    final next = upcoming.take(5).toList();

    // The web draws the four figures and the two board tiles as their own
    // cards on the canvas, with no panel around them, and puts only what is
    // next up inside a card.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LayoutBuilder(
            builder: (context, box) {
              final columns = box.maxWidth >= 880
                  ? 4
                  : box.maxWidth >= 520
                      ? 2
                      : 1;
              final tiles = <Widget>[
                _StatTile(
                  icon: Icons.play_arrow_rounded,
                  value: active.length,
                  label: _t('نشط', 'Active'),
                  color: DesktopTokens.accent,
                  onPressed: null,
                ),
                _StatTile(
                  icon: Icons.warning_amber_rounded,
                  value: overdue.length,
                  label: _t('متأخرة', 'Overdue'),
                  color: DesktopTokens.danger,
                  onPressed: null,
                ),
                _StatTile(
                  icon: Icons.event_outlined,
                  value: dueToday.length,
                  label: _t('مستحق اليوم', 'Due today'),
                  color: DesktopTokens.warning,
                  onPressed: null,
                ),
                _StatTile(
                  icon: Icons.balance_outlined,
                  value: _pendingApprovals,
                  label: _t('الاعتمادات', 'Approvals'),
                  color: DesktopTokens.accent,
                  onPressed: null,
                ),
              ];
              return Wrap(
                spacing: DesktopTokens.space16,
                runSpacing: DesktopTokens.space16,
                children: [
                  for (final tile in tiles)
                    SizedBox(
                      width: columns == 1
                          ? box.maxWidth
                          : (box.maxWidth -
                                  DesktopTokens.space16 * (columns - 1)) /
                              columns,
                      child: tile,
                    ),
                ],
              );
            },
          ),
          const SizedBox(height: DesktopTokens.space20),
          _BoardTile(
            icon: Icons.grid_view_rounded,
            title: _t('ورك ستيشن', 'Work station'),
            line: _t(
              'كل بوست في مرحلته، افتح البورد',
              'Every post in its stage, open the board',
            ),
            onPressed: () => widget.onOpen('/production-board'),
          ),
          const SizedBox(height: DesktopTokens.space12),
          _BoardTile(
            icon: Icons.apartment_rounded,
            title: _t('الشركة النهارده', 'The company today'),
            line: _t(
              'مين حاضر، وإيه المستني منك، وإيه اللي واقف',
              'Who is in, what is waiting on you, what is stuck',
            ),
            onPressed: () => widget.onOpen('/'),
          ),
          ],
        ),
        const SizedBox(height: DesktopTokens.space20),
        HrPanel(
          title: _t('القادم', 'Next up'),
          trailing: Text(
            _t('شوف الكل', 'View all'),
            style: const TextStyle(
              color: DesktopTokens.accent,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
          child: next.isEmpty
              ? HrEmpty(
                  // Tasks are saved on this PC, so with no line an empty list
                  // is "nothing saved yet", not "nothing is due".
                  widget.app.online
                      ? _t(
                          'مفيش مهام مستحقة عليك دلوقتي.',
                          'Nothing due on you right now.',
                        )
                      : _t(
                          'مفيش مهام محفوظة على الجهاز لسه. أول مزامنة هتجيبها.',
                          'No tasks are saved on this machine yet. The first '
                              'sync will bring them.',
                        ),
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final task in next)
                      _UpcomingRow(
                        title: task.title,
                        due: task.dueDate == null
                            ? '—'
                            : _shortDate(task.dueDate!),
                      ),
                  ],
                ),
        ),
      ],
    );
  }

  /// 7. Who is online, with the last login of everyone who is not.
  Widget _presence() {
    final online = _people.where((p) => p.online).length;
    return FinancePanel(
      eyebrow: 'Team',
      title: _t(
        'أونلاين دلوقتي ($online)',
        'Online now ($online)',
      ),
      trailing: FinanceButton(
        label: _t('تفاصيل الحضور', 'Attendance details'),
        onPressed: null,
      ),
      headingGap: DesktopTokens.space16,
      child: _people.isEmpty
          // Presence is read from the server: with no line nobody is listed
          // because nobody was asked.
          ? HrEmpty(
              widget.app.online
                  ? _t('مفيش حد ظاهر دلوقتي.', 'Nobody is listed right now.')
                  : _t('مش معروف مين أونلاين دلوقتي.', 'Who is online is not known right now.'),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final person in _people)
                  _PersonRow(
                    name: person.name,
                    online: person.online,
                    state: person.online
                        ? _t('متصل', 'Online')
                        : person.lastLogin == null
                            ? _t('غير متصل', 'Offline')
                            : _t(
                                'غير متصل - آخر دخول ${_loginStamp(person.lastLogin!)}',
                                'Offline - last login ${_loginStamp(person.lastLogin!)}',
                              ),
                  ),
              ],
            ),
    );
  }

  /// 8. Everything the system recorded, in the order the server sends it.
  ///
  /// The two buttons are drawn because the web draws them. They are not wired:
  /// the owner feed's own write paths are not in this build, and a button that
  /// posts a guessed path is worse than one that says it is not ready.
  Widget _activity() {
    final title = _t(
      'كل اللي سجّله النظام ($_unseen)',
      'Everything the system recorded ($_unseen)',
    );
    return FinancePanel(
      eyebrow: _t('المالكين', 'Owner feed'),
      title: title,
      trailing: FinanceButton(
        label: _t('علّم الكل كمقروء', 'Mark all read'),
        onPressed: null,
      ),
      headingGap: DesktopTokens.space16,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: FinanceButton(
              label: _t('شغّل تنبيهات الموبايل', 'Turn on mobile alerts'),
              onPressed: null,
            ),
          ),
          const SizedBox(height: DesktopTokens.space12),
          if (_feed.isEmpty)
            HrEmpty(
              widget.app.online
                  ? _t('مفيش حاجة اتسجلت لسه.', 'Nothing recorded yet.')
                  : _t(
                      'السجل بيتقرا من السيرفر، فمفيش حاجة تتقري دلوقتي.',
                      'The log is read from the server, so there is nothing to read now.',
                    ),
            )
          else
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 380),
              child: Scrollbar(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final row in _feed)
                        _FeedRowView(
                          when: _stamp(row.at),
                          action: feedActionLabel(row.action, arabic: _arabic),
                          actor: row.actor,
                        ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// 9. The company totals and the three charts.
  Widget _company() {
    final activeProjects =
        _projects.where((p) => p.status.toLowerCase() == 'active').length;
    final openTasks = _tasks.where((t) => t.isActive).length;
    final doneTasks = _tasks.where((t) => t.isDone).length;

    final workflow = <_Bar>[
      _Bar(_t('جديدة / مُسندة', 'New / assigned'), _stageCounts['New'] ?? 0,
          DesktopTokens.accent),
      _Bar(_t('قيد التنفيذ', 'In progress'),
          (_stageCounts['Assigned'] ?? 0) + (_stageCounts['Revision Required'] ?? 0),
          DesktopTokens.accent),
      _Bar(_t('قيد المراجعة', 'Under review'),
          _stageCounts['Pending Review'] ?? 0, DesktopTokens.accent),
      _Bar(_t('معتمد', 'Approved'), _stageCounts['Approved'] ?? 0,
          DesktopTokens.accent),
      _Bar(_t('منشورة', 'Published'), _stageCounts['Completed'] ?? 0,
          DesktopTokens.accent),
    ];
    final publishing = <_Bar>[
      _Bar(_t('قيد التنفيذ', 'In progress'),
          _publishCounts['In Progress'] ?? 0, DesktopTokens.warning),
      _Bar(_t('جاهز للنشر', 'Ready to publish'),
          _publishCounts['Ready for Publishing Station'] ?? 0,
          DesktopTokens.warning),
      _Bar(_t('محطة النشر', 'Publishing station'),
          _publishCounts['At Publishing Station'] ?? 0, DesktopTokens.warning),
      _Bar(_t('منشورة', 'Published'),
          (_publishCounts['Completed'] ?? 0) + (_publishCounts['Published'] ?? 0),
          DesktopTokens.warning),
    ];
    final byStatus = <String, int>{};
    for (final project in _projects) {
      final raw = project.status.isEmpty ? '—' : project.status;
      final key = _arabic ? (_projectStatusAr[raw] ?? raw) : raw;
      byStatus[key] = (byStatus[key] ?? 0) + 1;
    }

    return FinancePanel(
      eyebrow: _t('على مستوى الشركة', 'Company-wide'),
      title: _t('العمليات في نظرة', 'Operations at a glance'),
      headingGap: DesktopTokens.space20,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LayoutBuilder(
            builder: (context, box) {
              final columns = box.maxWidth >= 880
                  ? 4
                  : box.maxWidth >= 520
                      ? 2
                      : 1;
              final tiles = <Widget>[
                _Metric(
                  label: _t('العملاء النشطون', 'Active clients'),
                  value: _clients,
                  // A total that was never read is a dash, never the word
                  // "null" and never a zero.
                  note: _clients == null
                      ? _t('الإجمالي —', 'Total —')
                      : _t('الإجمالي $_clients', 'Total $_clients'),
                ),
                _Metric(
                  label: _t('المشاريع النشطة', 'Active projects'),
                  value: activeProjects,
                  note: _t('الإجمالي $activeProjects', 'Total $activeProjects'),
                ),
                _Metric(
                  label: _t('فتح المهام', 'Open tasks'),
                  value: openTasks,
                  note: _t('عبر المشاريع الظاهرة', 'Across visible projects'),
                ),
                _Metric(
                  label: _t('العمل المكتمل', 'Completed work'),
                  value: doneTasks,
                  note: _t(
                    'مهام فرعية مغلقة ومنشورة',
                    'Closed and published subtasks',
                  ),
                ),
              ];
              return Wrap(
                spacing: DesktopTokens.space16,
                runSpacing: DesktopTokens.space16,
                children: [
                  for (final tile in tiles)
                    SizedBox(
                      width: columns == 1
                          ? box.maxWidth
                          : (box.maxWidth -
                                  DesktopTokens.space16 * (columns - 1)) /
                              columns,
                      child: tile,
                    ),
                ],
              );
            },
          ),
          const SizedBox(height: DesktopTokens.space24),
          LayoutBuilder(
            builder: (context, box) {
              final wide = box.maxWidth >= 900;
              final charts = <Widget>[
                _BarChart(
                  eyebrow: _t('مسار العمل', 'Workflow path'),
                  bars: workflow,
                ),
                _BarChart(
                  eyebrow: _t('مسار النشر', 'Publishing path'),
                  bars: publishing,
                ),
                _StatusStack(
                  eyebrow: _t('المشاريع حسب الحالة', 'Projects by status'),
                  counts: byStatus,
                ),
              ];
              if (!wide) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var i = 0; i < charts.length; i++) ...[
                      if (i > 0) const SizedBox(height: DesktopTokens.space24),
                      charts[i],
                    ],
                  ],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (var i = 0; i < charts.length; i++) ...[
                    if (i > 0) const SizedBox(width: DesktopTokens.space20),
                    Expanded(child: charts[i]),
                  ],
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  /// 10. What is waiting for a decision from this person.
  Widget _needsYou() {
    return FinancePanel(
      eyebrow: _t('يحتاجك', 'Needs you'),
      title: _t('إجراء قيد الانتظار', 'Pending action'),
      headingGap: DesktopTokens.space20,
      child: _NeedsCard(
        eyebrow: _t('سجل اعتمادات المهام', 'Task approvals log'),
        count: _pendingApprovals,
        onPressed: null,
      ),
    );
  }

  /// 11-13. The connection, the records this machine holds, and the exceptions.
  Widget _homeViews() {
    return LayoutBuilder(
      builder: (context, box) {
        final wide = box.maxWidth >= 760;
        final metrics = <Widget>[
          _Metric(
            label: _t(
              'السجلات المخزَّنة مؤقتًا، كل النطاقات',
              'Cached records, all domains',
            ),
            value: _cachedRecords,
            note: null,
            headline: true,
          ),
          _Metric(
            label: _t('الاتصال', 'Connection'),
            value: null,
            text: widget.app.online
                ? _t('متصل', 'Online')
                : _t('غير متصل', 'Offline'),
            note: null,
            headline: true,
          ),
        ];
        final exceptions = FinancePanel(
          eyebrow: _t('الاستثناءات', 'Exceptions'),
          title: _t('ما يحتاج إلى قرار', 'What needs a decision'),
          headingGap: DesktopTokens.space16,
          child: _exceptions.isEmpty
              ? Text(
                  widget.app.online
                      ? _t(
                          'لا توجد استثناءات. كل ما يعرفه النظام يسير بشكل طبيعي.',
                          'No exceptions. Everything the system knows is running normally.',
                        )
                      : _t(
                          'الاستثناءات بتتحسب على السيرفر، فمفيش حاجة تتعرض دلوقتي.',
                          'Exceptions are worked out on the server, so none can be shown now.',
                        ),
                  style: const TextStyle(
                    color: DesktopTokens.meta,
                    fontSize: 13.5,
                    height: 1.6,
                  ),
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final row in _exceptions)
                      HrRow(title: row.title, subtitle: row.detail),
                  ],
                ),
        );
        final tiles = wide
            // The two headline figures sit side by side and share a height;
            // IntrinsicHeight is what lets them stretch inside a scrolling
            // column, where the height is unbounded.
            ? IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var i = 0; i < metrics.length; i++) ...[
                      if (i > 0) const SizedBox(width: DesktopTokens.space20),
                      Expanded(child: metrics[i]),
                    ],
                  ],
                ),
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < metrics.length; i++) ...[
                    if (i > 0) const SizedBox(height: DesktopTokens.space16),
                    metrics[i],
                  ],
                ],
              );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            tiles,
            const SizedBox(height: DesktopTokens.space20),
            exceptions,
          ],
        );
      },
    );
  }

  // --------------------------------------------------------------- stamps --

  static const _monthsAr = <String>[
    'يناير',
    'فبراير',
    'مارس',
    'أبريل',
    'مايو',
    'يونيو',
    'يوليو',
    'أغسطس',
    'سبتمبر',
    'أكتوبر',
    'نوفمبر',
    'ديسمبر',
  ];
  static const _monthsEn = <String>[
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  static const _weekdaysAr = <String>[
    'الاثنين',
    'الثلاثاء',
    'الأربعاء',
    'الخميس',
    'الجمعة',
    'السبت',
    'الأحد',
  ];
  static const _weekdaysEn = <String>[
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];

  /// «السبت 19 ديسمبر» - the weekday, the day and the month, as the heading
  /// of the web's page names the day.
  String _longDate(DateTime at) {
    final month = _arabic ? _monthsAr[at.month - 1] : _monthsEn[at.month - 1];
    final weekday =
        _arabic ? _weekdaysAr[at.weekday - 1] : _weekdaysEn[at.weekday - 1];
    return '$weekday ${at.day} $month';
  }

  /// «19 ديسمبر 2026، 9:24 م» - the activity table's own stamp.
  String _stamp(DateTime? at) {
    if (at == null) return '';
    final month = _arabic ? _monthsAr[at.month - 1] : _monthsEn[at.month - 1];
    final hour12 = at.hour % 12 == 0 ? 12 : at.hour % 12;
    final minute = at.minute.toString().padLeft(2, '0');
    final suffix = at.hour < 12
        ? (_arabic ? 'ص' : 'AM')
        : (_arabic ? 'م' : 'PM');
    return _arabic
        ? '${at.day} $month ${at.year}، $hour12:$minute $suffix'
        : '${at.day} $month ${at.year}, $hour12:$minute $suffix';
  }

  /// «Dec 19 21:11» - the roster's own stamp, which the web prints in English
  /// even in the Arabic interface.
  String _loginStamp(DateTime at) =>
      '${_monthsEn[at.month - 1]} ${at.day} '
      '${at.hour.toString().padLeft(2, '0')}:'
      '${at.minute.toString().padLeft(2, '0')}';

  /// «19 ديسمبر» - the due date of a row in what is next up.
  String _shortDate(DateTime at) =>
      '${at.day} ${_arabic ? _monthsAr[at.month - 1] : _monthsEn[at.month - 1]}';
}

// ------------------------------------------------------------------ models --

List<Map<String, dynamic>> _list(Object? value) => <Map<String, dynamic>>[
      if (value is List)
        for (final row in value)
          if (row is Map) row.cast<String, dynamic>(),
    ];

List<Map<String, dynamic>> _rows(ApiResult result) => _list(result.map?['items']);

/// An endpoint that answers with a bare array on some routes and a paged
/// object on others.
List<Map<String, dynamic>> _anyRows(ApiResult result) =>
    result.map?['items'] is List ? _rows(result) : _list(result.json);

String _str(Object? value) => value is String ? value : '';

int _int(Object? value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value) ?? 0;
  return 0;
}

int? _intOrNull(Object? value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value);
  return null;
}

bool _bool(Object? value) => value == true;

/// The server sends its timestamps in UTC, sometimes with the Z and sometimes
/// without. A naive value is UTC here, not the machine's own clock: the web
/// converts it the same way, and a stamp that skips the conversion would read
/// two hours early on the office PC.
DateTime? _utc(Object? value) {
  if (value is! String || value.isEmpty) return null;
  final parsed = DateTime.tryParse(value);
  if (parsed == null) return null;
  return parsed.isUtc ? parsed : DateTime.utc(
        parsed.year,
        parsed.month,
        parsed.day,
        parsed.hour,
        parsed.minute,
        parsed.second,
        parsed.millisecond,
        parsed.microsecond,
      );
}

class _Person {
  const _Person({
    required this.name,
    required this.online,
    required this.lastLogin,
  });

  factory _Person.fromJson(Map<String, dynamic> json) {
    final last = _utc(json['last_login_at']);
    return _Person(
      name: _str(json['name']).isEmpty ? '—' : _str(json['name']),
      online: _bool(json['online']),
      lastLogin: last?.toLocal(),
    );
  }

  final String name;
  final bool online;
  final DateTime? lastLogin;
}

class _FeedRow {
  const _FeedRow({required this.at, required this.action, required this.actor});

  factory _FeedRow.fromJson(Map<String, dynamic> json) => _FeedRow(
        at: _utc(json['occurred_at'])?.toLocal(),
        action: _str(json['action']),
        actor: _str(json['actor_name']).isEmpty ? '—' : _str(json['actor_name']),
      );

  final DateTime? at;
  final String action;
  final String actor;
}

class _TaskRow {
  const _TaskRow({
    required this.id,
    required this.title,
    required this.status,
    required this.performer,
    required this.dueDate,
  });

  factory _TaskRow.fromJson(Map<String, dynamic> json) => _TaskRow(
        id: _int(json['task_id']),
        title: _str(json['title']),
        status: _str(json['status']),
        performer: _intOrNull(json['performer_user_id']),
        dueDate: _utc(json['due_date'])?.toLocal(),
      );

  final int id;
  final String title;
  final String status;
  final int? performer;
  final DateTime? dueDate;

  bool isMine(int? userId) => userId != null && performer == userId;

  /// A task still in someone's hands. The two that are out of them are the
  /// approved-and-done pair the web counts as completed work.
  bool get isDone =>
      status == 'Closed & Published' || status == 'Published';

  bool get isActive => !isDone && status != 'Cancelled' && status != 'Draft';

  bool isOverdue(DateTime now) {
    final due = dueDate;
    if (due == null) return false;
    final today = DateTime(now.year, now.month, now.day);
    return DateTime(due.year, due.month, due.day).isBefore(today);
  }

  bool isDueToday(DateTime now) {
    final due = dueDate;
    if (due == null) return false;
    return due.year == now.year && due.month == now.month && due.day == now.day;
  }

  static int byDueDate(_TaskRow a, _TaskRow b) {
    final left = a.dueDate;
    final right = b.dueDate;
    if (left == null && right == null) return a.id.compareTo(b.id);
    if (left == null) return 1;
    if (right == null) return -1;
    return left.compareTo(right);
  }
}

class _ProjectRow {
  const _ProjectRow({required this.id, required this.name, required this.status});

  factory _ProjectRow.fromJson(Map<String, dynamic> json) => _ProjectRow(
        id: _int(json['project_id']),
        name: _str(json['name']),
        status: _str(json['status']),
      );

  final int id;
  final String name;
  final String status;
}

class _ExceptionRow {
  const _ExceptionRow({required this.title, required this.detail});

  factory _ExceptionRow.fromJson(Map<String, dynamic> json) {
    final title = _str(json['title']).isNotEmpty
        ? _str(json['title'])
        : _str(json['task_title']).isNotEmpty
            ? _str(json['task_title'])
            : _str(json['reason']).isNotEmpty
                ? _str(json['reason'])
                : _str(json['exception_reason']);
    final detail = _str(json['detail']).isNotEmpty
        ? _str(json['detail'])
        : _str(json['note']);
    return _ExceptionRow(
      title: title.isEmpty ? '—' : title,
      detail: detail.isEmpty ? null : detail,
    );
  }

  final String title;
  final String? detail;
}

// ----------------------------------------------------------------- widgets --

class _DateBlock extends StatelessWidget {
  const _DateBlock({required this.date, required this.punch});

  final String date;
  final String punch;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            date,
            style: const TextStyle(
              color: DesktopTokens.ink,
              fontSize: 15,
              fontWeight: FontWeight.w700,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            punch,
            style: const TextStyle(
              color: DesktopTokens.meta,
              fontSize: 12.5,
              height: 1.5,
            ),
          ),
        ],
      );
}

/// One quick-access tile: the web's own icon file, the label under it, and the
/// same rounded square. A tile with no page behind it draws without a press.
class _QuickTile extends StatelessWidget {
  const _QuickTile({
    required this.label,
    required this.icon,
    required this.onPressed,
  });

  final String label;
  final String? icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 92,
        child: Material(
          color: DesktopTokens.column,
          shape: RoundedRectangleBorder(
            side: const BorderSide(color: DesktopTokens.hairline),
            borderRadius: BorderRadius.circular(DesktopTokens.radiusField),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onPressed,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    height: 26,
                    child: icon == null
                        ? const Icon(
                            Icons.add,
                            size: 22,
                            color: DesktopTokens.accent,
                          )
                        : workspaceIcon(icon!, 22, DesktopTokens.accent),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    label,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: DesktopTokens.secondary,
                      fontSize: 12,
                      height: 1.4,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.icon,
    required this.value,
    required this.label,
    required this.color,
    required this.onPressed,
  });

  final IconData icon;
  final int value;
  final String label;
  final Color color;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => Material(
        color: DesktopTokens.column,
        shape: RoundedRectangleBorder(
          side: const BorderSide(color: DesktopTokens.hairline),
          borderRadius: BorderRadius.circular(DesktopTokens.radiusCard),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPressed,
          child: Padding(
            padding: const EdgeInsets.all(DesktopTokens.space16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icon, size: 18, color: color),
                const SizedBox(height: DesktopTokens.space8),
                Text(
                  '$value',
                  style: TextStyle(
                    color: DesktopTokens.ink,
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    height: 1.2,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  label,
                  style: const TextStyle(
                    color: DesktopTokens.meta,
                    fontSize: 12.5,
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
}

class _BoardTile extends StatelessWidget {
  const _BoardTile({
    required this.icon,
    required this.title,
    required this.line,
    required this.onPressed,
  });

  final IconData icon;
  final String title;
  final String line;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => Material(
        color: DesktopTokens.column,
        shape: RoundedRectangleBorder(
          side: const BorderSide(color: DesktopTokens.hairline),
          borderRadius: BorderRadius.circular(DesktopTokens.radiusCard),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPressed,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: DesktopTokens.space20,
              vertical: DesktopTokens.space16,
            ),
            child: Row(
              children: [
                Icon(icon, size: 20, color: DesktopTokens.accent),
                const SizedBox(width: DesktopTokens.space16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          color: DesktopTokens.ink,
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          height: 1.5,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        line,
                        style: const TextStyle(
                          color: DesktopTokens.meta,
                          fontSize: 12.5,
                          height: 1.5,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: DesktopTokens.space12),
                const Icon(
                  Icons.arrow_forward,
                  size: 16,
                  color: DesktopTokens.meta,
                ),
              ],
            ),
          ),
        ),
      );
}

class _UpcomingRow extends StatelessWidget {
  const _UpcomingRow({required this.title, required this.due});

  final String title;
  final String due;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 9),
        child: Row(
          children: [
            Expanded(
              child: Text(
                title,
                style: const TextStyle(
                  color: DesktopTokens.ink,
                  fontSize: 14,
                  height: 1.5,
                ),
              ),
            ),
            const SizedBox(width: DesktopTokens.space16),
            Text(
              due,
              style: const TextStyle(
                color: DesktopTokens.meta,
                fontSize: 12.5,
                height: 1.5,
              ),
            ),
          ],
        ),
      );
}

class _PersonRow extends StatelessWidget {
  const _PersonRow({
    required this.name,
    required this.online,
    required this.state,
  });

  final String name;
  final bool online;
  final String state;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(
                color: online ? DesktopTokens.accent : DesktopTokens.hairline,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: DesktopTokens.space12),
            Expanded(
              child: Text(
                name,
                style: const TextStyle(
                  color: DesktopTokens.ink,
                  fontSize: 14,
                  height: 1.5,
                ),
              ),
            ),
            const SizedBox(width: DesktopTokens.space16),
            Text(
              state,
              textDirection: TextDirection.rtl,
              style: TextStyle(
                color: online ? DesktopTokens.accent : DesktopTokens.meta,
                fontSize: 12.5,
                height: 1.5,
              ),
            ),
          ],
        ),
      );
}

class _FeedRowView extends StatelessWidget {
  const _FeedRowView({
    required this.when,
    required this.action,
    required this.actor,
  });

  final String when;
  final String action;
  final String actor;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(
          children: [
            SizedBox(
              width: 168,
              child: Text(
                when,
                style: const TextStyle(
                  color: DesktopTokens.meta,
                  fontSize: 12.5,
                  height: 1.5,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ),
            const SizedBox(width: DesktopTokens.space12),
            Expanded(
              child: Text(
                action,
                style: const TextStyle(
                  color: DesktopTokens.ink,
                  fontSize: 13.5,
                  height: 1.5,
                ),
              ),
            ),
            const SizedBox(width: DesktopTokens.space12),
            SizedBox(
              width: 200,
              child: Text(
                actor,
                textAlign: TextAlign.end,
                style: const TextStyle(
                  color: DesktopTokens.secondary,
                  fontSize: 12.5,
                  height: 1.5,
                ),
              ),
            ),
          ],
        ),
      );
}

class _Metric extends StatelessWidget {
  const _Metric({
    required this.label,
    required this.value,
    required this.note,
    this.text,
    this.headline = false,
  });

  final String label;
  final int? value;
  final String? note;
  final String? text;
  final bool headline;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(DesktopTokens.space20),
        decoration: BoxDecoration(
          color: DesktopTokens.column,
          borderRadius: BorderRadius.circular(DesktopTokens.radiusCard),
          border: Border.all(color: DesktopTokens.hairline),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: const TextStyle(
                color: DesktopTokens.meta,
                fontSize: 12.5,
                height: 1.5,
              ),
            ),
            const SizedBox(height: DesktopTokens.space8),
            Text(
              text ?? (value == null ? '—' : '$value'),
              style: TextStyle(
                color: DesktopTokens.ink,
                fontSize: headline ? 26 : 24,
                fontWeight: FontWeight.w800,
                height: 1.2,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            if (note != null) ...[
              const SizedBox(height: 4),
              Text(
                note!,
                style: const TextStyle(
                  color: DesktopTokens.meta,
                  fontSize: 11.5,
                  height: 1.5,
                ),
              ),
            ],
          ],
        ),
      );
}

class _Bar {
  const _Bar(this.label, this.value, this.color);

  final String label;
  final int value;
  final Color color;
}

class _BarChart extends StatelessWidget {
  const _BarChart({required this.eyebrow, required this.bars});

  final String eyebrow;
  final List<_Bar> bars;

  @override
  Widget build(BuildContext context) {
    var max = 0;
    for (final bar in bars) {
      if (bar.value > max) max = bar.value;
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          eyebrow,
          style: const TextStyle(
            color: DesktopTokens.accent,
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            height: 1.5,
          ),
        ),
        const SizedBox(height: DesktopTokens.space12),
        for (final bar in bars)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(
              children: [
                SizedBox(
                  width: 96,
                  child: Text(
                    bar.label,
                    style: const TextStyle(
                      color: DesktopTokens.secondary,
                      fontSize: 12,
                      height: 1.4,
                    ),
                  ),
                ),
                const SizedBox(width: DesktopTokens.space8),
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(3),
                    child: Container(
                      height: 8,
                      color: DesktopTokens.sunken,
                      child: FractionallySizedBox(
                        alignment: AlignmentDirectional.centerStart,
                        widthFactor: max == 0 ? 0 : bar.value / max,
                        child: Container(color: bar.color),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: DesktopTokens.space8),
                SizedBox(
                  width: 34,
                  child: Text(
                    '${bar.value}',
                    textAlign: TextAlign.end,
                    style: const TextStyle(
                      color: DesktopTokens.ink,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      height: 1.4,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _StatusStack extends StatelessWidget {
  const _StatusStack({required this.eyebrow, required this.counts});

  final String eyebrow;
  final Map<String, int> counts;

  static const _colors = <Color>[
    DesktopTokens.accent,
    DesktopTokens.warning,
    DesktopTokens.info,
    DesktopTokens.success,
    DesktopTokens.danger,
  ];

  @override
  Widget build(BuildContext context) {
    final entries = counts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final total = entries.fold<int>(0, (sum, e) => sum + e.value);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          eyebrow,
          style: const TextStyle(
            color: DesktopTokens.accent,
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            height: 1.5,
          ),
        ),
        const SizedBox(height: DesktopTokens.space12),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: SizedBox(
            height: 12,
            child: total == 0
                ? const ColoredBox(color: DesktopTokens.sunken)
                : Row(
                    children: [
                      for (var i = 0; i < entries.length; i++)
                        Expanded(
                          flex: entries[i].value,
                          child: ColoredBox(
                            color: _colors[i % _colors.length],
                          ),
                        ),
                    ],
                  ),
          ),
        ),
        const SizedBox(height: DesktopTokens.space16),
        for (var i = 0; i < entries.length; i++)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(
              children: [
                Container(
                  width: 9,
                  height: 9,
                  decoration: BoxDecoration(
                    color: _colors[i % _colors.length],
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(width: DesktopTokens.space8),
                Expanded(
                  child: Text(
                    entries[i].key,
                    style: const TextStyle(
                      color: DesktopTokens.secondary,
                      fontSize: 12.5,
                      height: 1.4,
                    ),
                  ),
                ),
                Text(
                  '${entries[i].value}',
                  style: const TextStyle(
                    color: DesktopTokens.ink,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    height: 1.4,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
        if (entries.isEmpty)
          const Text(
            '—',
            style: TextStyle(color: DesktopTokens.meta, fontSize: 12.5),
          ),
      ],
    );
  }
}

class _NeedsCard extends StatelessWidget {
  const _NeedsCard({
    required this.eyebrow,
    required this.count,
    required this.onPressed,
  });

  final String eyebrow;
  final int count;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => Material(
        color: DesktopTokens.column,
        shape: RoundedRectangleBorder(
          side: const BorderSide(color: DesktopTokens.hairline),
          borderRadius: BorderRadius.circular(DesktopTokens.radiusCard),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPressed,
          child: Padding(
            padding: const EdgeInsets.all(DesktopTokens.space20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        eyebrow,
                        style: const TextStyle(
                          color: DesktopTokens.accent,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          height: 1.5,
                        ),
                      ),
                    ),
                    const Icon(
                      Icons.arrow_forward,
                      size: 15,
                      color: DesktopTokens.meta,
                    ),
                  ],
                ),
                const SizedBox(height: DesktopTokens.space16),
                Text(
                  '$count',
                  style: const TextStyle(
                    color: DesktopTokens.ink,
                    fontSize: 26,
                    fontWeight: FontWeight.w800,
                    height: 1.2,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
}
