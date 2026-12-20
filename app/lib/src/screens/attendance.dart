// Keep Material aligned with the application dependency.
// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:gempire_sync/gempire_sync.dart';

import '../app_state.dart';
import '../design/desktop_tokens.dart';
import '../page_api.dart';
import '../rail_titles.dart';
import '../strings.dart';
import '../shell/desktop_shell.dart';
import 'finance/finance_widgets.dart';
import 'hr/hr_data.dart';
import 'hr/hr_widgets.dart';
import 'offline/offline_notice.dart';

/// Attendance, drawn the way the web draws it.
///
/// The page is the same four things the live site shows in this order: the
/// person's own day with the punch, the last thirty days, the overtime waiting
/// for a decision, and - for the accounts allowed to see it - the whole
/// company's register for today. Then the office settings, read only.
///
/// The punch is still the one write that cannot be queued: it only means
/// something from the office network, and the button says so before it is
/// pressed rather than after it fails. The correction request stays as the way
/// out when the line was down - it is the desktop's own answer to a day that
/// was not punched, and the web has no equivalent on this page.
class AttendanceScreen extends StatefulWidget {
  const AttendanceScreen({
    super.key,
    required this.app,
    this.onBack,
    this.api,
    this.now,
  });

  final AppState app;
  final VoidCallback? onBack;

  /// Injected by a test. In the app it is [AppState.pageApi].
  final PageApi? api;

  /// The clock, injectable so a render can pin the day it draws.
  final DateTime Function()? now;

  @override
  State<AttendanceScreen> createState() => _AttendanceScreenState();
}

class _AttendanceScreenState extends State<AttendanceScreen> {
  final _date = TextEditingController();
  final _in = TextEditingController();
  final _out = TextEditingController();
  final _reason = TextEditingController();
  final _registerKey = GlobalKey();
  final _scroll = ScrollController();

  AttendanceToday? _today;
  AttendanceMine? _mine;
  List<Map<String, dynamic>> _overtime = const [];
  List<AttendanceDayRow> _day = const [];
  AttendanceSettings? _settings;
  bool _loading = true;
  String? _error;

  // تسجيل يدوي: the day, the reason, and one row of times per employee. The
  // web draws it under today's register and posts all the rows in one call.
  final _manualDate = TextEditingController();
  final _manualReason = TextEditingController();
  final Map<int, TextEditingController> _manualIn = {};
  final Map<int, TextEditingController> _manualOut = {};
  List<AttendanceDayRow> _manualPeople = const [];
  bool _manualSaving = false;
  String? _manualMessage;

  // إعدادات الحضور: the six fields the web sends in one save, held here as the
  // controls change them and sent together by the save button.
  bool _addCurrentNetwork = false;
  bool _clearNetworks = false;
  String? _addNetwork;
  int? _removeNetworkIndex;
  final _workStart = TextEditingController();
  final _workEnd = TextEditingController();
  final _networkInput = TextEditingController();
  final _codeSeconds = TextEditingController();
  bool _settingsSaving = false;
  String? _settingsMessage;

  PageApi? get _api => widget.api ?? widget.app.pageApi;

  /// The same answer, split the way the web splits it: what is still waiting
  /// for a decision, and what has already been decided.
  static String _overtimeStatus(Map<String, dynamic> row) =>
      row['status']?.toString() ?? 'pending';

  List<Map<String, dynamic>> get _pendingOvertime => [
    for (final row in _overtime)
      if (_overtimeStatus(row) == 'pending') row,
  ];

  List<Map<String, dynamic>> get _decidedOvertime => [
    for (final row in _overtime)
      if (_overtimeStatus(row) != 'pending') row,
  ];

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void dispose() {
    _date.dispose();
    _in.dispose();
    _out.dispose();
    _reason.dispose();
    _scroll.dispose();
    _manualDate.dispose();
    _manualReason.dispose();
    _networkInput.dispose();
    _codeSeconds.dispose();
    _workStart.dispose();
    _workEnd.dispose();
    for (final controller in [
      ..._manualIn.values,
      ..._manualOut.values,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  /// The people the manual register lists: everyone the page already knows
  /// from today's register, or the directory when this account may file a
  /// manual day but does not see the register.
  Future<void> _loadManualPeople() async {
    final api = _api;
    if (api == null) return;
    if (_day.isNotEmpty) {
      _syncManualRows(_day);
      return;
    }
    final result = await api.get('/internal/employees');
    if (!mounted) return;
    final items = result.map?['items'];
    if (items is! List) return;
    setState(() {
      _manualPeople = [
        for (final row in items)
          if (row is Map<String, dynamic>)
            AttendanceDayRow(
              userId: int.tryParse('${row['user_id'] ?? ''}') ?? 0,
              name: '${row['name'] ?? ''}',
              record: null,
              lateMonthMinutes: 0,
            ),
      ];
    });
    _syncManualRows(_manualPeople);
  }

  void _syncManualRows(List<AttendanceDayRow> people) {
    for (final person in people) {
      _manualIn.putIfAbsent(person.userId, TextEditingController.new);
      _manualOut.putIfAbsent(person.userId, TextEditingController.new);
    }
    if (_manualDate.text.isEmpty) {
      _manualDate.text = _today?.workDate ?? '';
    }
  }

  /// One call for the whole day: the date, the reason, and every row that has
  /// a time in it. A row left blank is not sent, so a save cannot invent a day
  /// for someone who did not work.
  Future<void> _saveManual() async {
    final api = _api;
    final date = _manualDate.text.trim();
    final reason = _manualReason.text.trim();
    if (api == null || date.isEmpty || reason.isEmpty || _manualSaving) return;
    final rows = <Map<String, dynamic>>[];
    for (final person in _manualPeople.isEmpty ? _day : _manualPeople) {
      final checkIn = _manualIn[person.userId]?.text.trim() ?? '';
      final checkOut = _manualOut[person.userId]?.text.trim() ?? '';
      if (checkIn.isEmpty && checkOut.isEmpty) continue;
      rows.add({
        'user_id': person.userId,
        if (checkIn.isNotEmpty) 'check_in': checkIn,
        if (checkOut.isNotEmpty) 'check_out': checkOut,
      });
    }
    if (rows.isEmpty) {
      setState(() => _manualMessage = 'اكتب وقت حضور أو انصراف لموظف واحد على الأقل.');
      return;
    }
    setState(() {
      _manualSaving = true;
      _manualMessage = null;
    });
    final result = await api.post(
      '/attendance/manual',
      body: {'work_date': date, 'reason': reason, 'rows': rows},
    );
    if (!mounted) return;
    setState(() {
      _manualSaving = false;
      _manualMessage = result.kind == ApiResultKind.ok
          ? 'تم حفظ التسجيل اليدوي.'
          : 'تعذّر حفظ التسجيل اليدوي. راجع الأوقات وجرّب تاني.';
    });
    if (result.kind == ApiResultKind.ok) {
      for (final controller in _manualIn.values) {
        controller.clear();
      }
      for (final controller in _manualOut.values) {
        controller.clear();
      }
      _manualReason.clear();
      await _load();
    }
  }

  /// The six fields the web saves in one call. Each control below only sets
  /// one of them; nothing reaches the server until the save button is pressed.
  Future<void> _saveSettings() async {
    final api = _api;
    if (api == null || _settingsSaving) return;
    setState(() {
      _settingsSaving = true;
      _settingsMessage = null;
    });
    final result = await api.post(
      '/attendance/settings',
      body: {
        'add_current_network': _addCurrentNetwork,
        'clear_office_networks': _clearNetworks,
        'work_start': _workStart.text.trim(),
        'work_end': _workEnd.text.trim(),
        if (_addNetwork != null) 'add_network': _addNetwork,
        if (_removeNetworkIndex != null)
          'remove_network_index': _removeNetworkIndex,
      },
    );
    if (!mounted) return;
    setState(() {
      _settingsSaving = false;
      _settingsMessage = result.kind == ApiResultKind.ok
          ? 'تم حفظ إعدادات الحضور.'
          : 'تعذّر حفظ الإعدادات. جرّب تاني.';
      if (result.kind == ApiResultKind.ok) {
        _addCurrentNetwork = false;
        _clearNetworks = false;
        _addNetwork = null;
        _removeNetworkIndex = null;
        _networkInput.clear();
      }
    });
    if (result.kind == ApiResultKind.ok) await _load();
  }

  /// كود المكتب on or off, and how long one code lives. One endpoint, the
  /// three bodies the web sends to it.
  Future<void> _officeCode(Map<String, dynamic> body) async {
    final api = _api;
    if (api == null) return;
    setState(() => _settingsMessage = null);
    final result = await api.post('/attendance/office-code', body: body);
    if (!mounted) return;
    setState(() {
      _settingsMessage = result.kind == ApiResultKind.ok
          ? 'تم تحديث كود المكتب.'
          : 'تعذّر تحديث كود المكتب.';
    });
    if (result.kind == ApiResultKind.ok) await _load();
  }

  Future<void> _load() async {
    final api = _api;
    if (api == null) {
      setState(() {
        _loading = false;
        _error = 'الصفحة محتاجة اتصال بالسيرفر.';
      });
      return;
    }
    setState(() => _loading = true);

    final today = await api.get('/attendance/today');
    final mine = await api.get('/attendance/my', query: const {'days': '30'});
    final overtime = await api.get(
      '/attendance/overtime',
      query: const {'status': 'all'},
    );
    final settings = await api.get('/attendance/settings');
    if (!mounted) return;

    if (!today.ok) {
      setState(() {
        _loading = false;
        _error = today.kind == ApiResultKind.offline
            ? 'مفيش اتصال. سجل الحضور محتاج السيرفر.'
            : 'مش قادرين نقرأ حضور النهارده دلوقتي.';
      });
      return;
    }

    final parsedToday = AttendanceToday.fromJson(today.json);
    List<AttendanceDayRow> day = const [];
    if (parsedToday != null && parsedToday.canViewRegister) {
      final register = await api.get(
        '/attendance/day',
        query: {'work_date': parsedToday.workDate},
      );
      if (register.ok && register.map != null) {
        final rows = register.map!['employees'];
        if (rows is List) {
          day = [
            for (final row in rows)
              if (row is Map) AttendanceDayRow.fromJson(row),
          ];
        }
      }
    }
    if (!mounted) return;

    setState(() {
      _today = parsedToday;
      _mine = mine.ok ? AttendanceMine.fromJson(mine.json) : null;
      _overtime = overtime.ok && overtime.list != null
          ? [
              for (final row in overtime.list!)
                if (row is Map) row.cast<String, dynamic>(),
            ]
          : const [];
      _day = day;
      _settings = settings.ok ? AttendanceSettings.fromJson(settings.json) : null;
      final loaded = _settings;
      if (loaded != null) {
        if (_workStart.text.isEmpty) _workStart.text = loaded.workStart;
        if (_workEnd.text.isEmpty) _workEnd.text = loaded.workEnd;
        if (_codeSeconds.text.isEmpty) {
          _codeSeconds.text = '${loaded.officeCodeSeconds}';
        }
      }
      _loading = false;
      _error = parsedToday == null
          ? 'مش قادرين نقرأ حضور النهارده دلوقتي.'
          : null;
    });
    if (parsedToday != null && parsedToday.canManualEntry) {
      await _loadManualPeople();
      if (mounted) setState(() {});
    }
  }

  /// The one write in this app that cannot be taken back. The web asks first,
  /// and asks for the office code when the office has one switched on, so the
  /// desktop asks the same question in the same order.
  Future<void> _punch({required bool checkIn}) async {
    final today = _today;
    if (today == null) return;
    final code = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: DesktopTokens.raised,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(DesktopTokens.radiusSheet),
        ),
        title: Text(
          checkIn ? 'تأكيد تسجيل حضورك دلوقتي؟' : 'تأكيد تسجيل انصرافك دلوقتي؟',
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
              checkIn
                  ? 'البصمة بتتسجل بالوقت الحالي ومكانك على شبكة المكتب. مش هينفع تترجع بعد كده.'
                  : 'الانصراف بيتسجل بالوقت الحالي. مش هينفع يترجع بعد كده.',
              size: 14,
            ),
            if (today.officeCodeRequired) ...[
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
            child: const Text('إلغاء'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: DesktopTokens.accent,
              foregroundColor: DesktopTokens.onAccent,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('أيوه، أكد'),
          ),
        ],
      ),
    );
    final officeCode = code.text.trim();
    code.dispose();
    if (confirmed != true || !mounted) return;
    await widget.app.punch(
      checkIn: checkIn,
      officeCode: officeCode.isEmpty ? null : officeCode,
    );
    if (!mounted) return;
    await _load();
  }

  void _jumpToRegister() {
    final context = _registerKey.currentContext;
    if (context == null) return;
    unawaited(
      Scrollable.ensureVisible(
        context,
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOut,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final app = widget.app;
    final today = _today;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    String t(String ar, String en) => rtl ? ar : en;

    final workHours = today == null
        ? ''
        : t(
            'مواعيد الشغل الرسمية: ${today.workStart} - ${today.workEnd}',
            'Official hours: ${today.workStart} - ${today.workEnd}',
          );

    // The shell mounts a page body without a Material ancestor of its own,
    // and a field without one asserts. The page owns its surface.
    return Material(
      // The workspace paints the ground (canvas plus the web's two glows);
      // this Material exists to give fields an ancestor, not to fill.
      color: Colors.transparent,
      child: FinancePageBody(
      eyebrow: t('الأفراد', 'People'),
      title: railTitle(app, RailRoutes.attendance, Ar.attendance),
      description: t(
        'اضغط لتأكيد حضورك وانصرافك. $workHours',
        'Tap to confirm your check-in and check-out. $workHours',
      ),
      refreshLabel: t('تحديث', 'Refresh'),
      onRefresh: () => unawaited(_load()),
      // The door to the register sheet, where the web puts it: its attendance
      // page links to /attendance/register with this same label. The shell is
      // asked for that route. A page drawn without a shell (a test, a preview)
      // keeps this page's own behaviour and scrolls to its register card.
      headingAction: HrGoldButton(
        label: t('سجل الحضور', 'Register'),
        onPressed: () {
          final shell = ShellNavigator.maybeOf(context);
          if (shell == null) {
            _jumpToRegister();
            return;
          }
          shell.open('/attendance/register');
        },
      ),
      descriptionLines: 2,
      children: [
        // The strip above the page already says there is no line, and this
        // page's own banner said it a second time. One message, not two.
        if (_error != null && OfflineScope.isOnline(context)) ...[
          HrStrip(
            text: _error!,
            color: DesktopTokens.warning,
            icon: Icons.wifi_off,
          ),
          const SizedBox(height: DesktopTokens.space24),
        ],
        if (_loading && today == null)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 60),
            child: Center(
              child: CircularProgressIndicator(color: DesktopTokens.accent),
            ),
          ),
        if (today != null) ...[
          // The web warns above the card when the punch will not count, so the
          // person sees why before pressing rather than after being refused.
          if (_settings != null &&
              _settings!.networkConfigured &&
              !_settings!.onOfficeNetworkNow) ...[
            HrStrip(
              text: t(
                'أنت مش على شبكة الشركة دلوقتي. البصمة ممكن تترفض.',
                'You are not on the company network. The punch may be refused.',
              ),
              color: DesktopTokens.warning,
              icon: Icons.wifi_off,
            ),
            const SizedBox(height: DesktopTokens.space16),
          ],
          _RegisterPanel(
            key: _registerKey,
            today: today,
            settings: _settings,
            online: app.online,
            punchMessage: app.punchMessage,
            error: app.error,
            arabic: rtl,
            onPunch: _punch,
          ),
          const SizedBox(height: DesktopTokens.space40),
          HrSectionHeading(t('آخر 30 يوم ليا', 'My last 30 days')),
          if (_mine == null || _mine!.records.isEmpty)
            HrPanel(
              child: HrEmpty(
                t(
                  'مفيش حضور مسجل في آخر 30 يوم.',
                  'No attendance recorded in the last 30 days.',
                ),
              ),
            )
          else
            for (final record in _mine!.records) ...[
              _DayCard(record: record, arabic: rtl),
              const SizedBox(height: DesktopTokens.space12),
            ],
          const SizedBox(height: DesktopTokens.space24),
          HrSectionHeading(t('أوفر تايم مستني الموافقة', 'Overtime awaiting approval')),
          HrPanel(
            child: _pendingOvertime.isEmpty
                ? HrEmpty(
                    t(
                      'مفيش طلبات أوفر تايم مستنية.',
                      'No overtime requests waiting.',
                    ),
                  )
                : Column(
                    children: [
                      for (final row in _pendingOvertime)
                        HrRow(
                          title: hrDay('${row['work_date'] ?? ''}'),
                          trailing: hrMinutes(
                            int.tryParse('${row['minutes'] ?? 0}') ?? 0,
                          ),
                          pill: HrPill(
                            t('قيد الانتظار', 'Waiting'),
                            color: DesktopTokens.warning,
                          ),
                        ),
                    ],
                  ),
          ),
          if (_decidedOvertime.isNotEmpty) ...[
            const SizedBox(height: DesktopTokens.space24),
            HrSectionHeading(
              t('أوفر تايم تم البت فيه', 'Overtime already decided'),
            ),
            HrPanel(
              child: Column(
                children: [
                  for (final row in _decidedOvertime)
                    HrRow(
                      title: hrDay('${row['work_date'] ?? ''}'),
                      trailing: hrMinutes(
                        int.tryParse('${row['minutes'] ?? 0}') ?? 0,
                      ),
                      pill: HrPill(
                        '${row['status']}' == 'approved'
                            ? Ar.leaveApproved
                            : En.tr(Ar.leaveDeclined, En.leaveDeclined),
                        color: '${row['status']}' == 'approved'
                            ? DesktopTokens.success
                            : DesktopTokens.danger,
                      ),
                    ),
                ],
              ),
            ),
          ],
          if (today.canViewRegister) ...[
            const SizedBox(height: DesktopTokens.space40),
            HrSectionHeading(
              t('كشف حضور النهارده', "Today's attendance register"),
              trailing: Text(
                hrDay(today.workDate),
                style: const TextStyle(
                  color: DesktopTokens.meta,
                  fontSize: 13,
                ),
              ),
            ),
            HrPanel(
              padding: const EdgeInsets.symmetric(
                horizontal: DesktopTokens.space24,
                vertical: DesktopTokens.space12,
              ),
              child: _day.isEmpty
                  ? HrEmpty(t('مفيش موظفين في الكشف.', 'Nobody on the register.'))
                  : Column(
                      children: [
                        for (final row in _day)
                          HrRow(
                            title: row.name,
                            trailingWidget: HrSpanText(
                              checkIn: row.record?.checkInLocal,
                              checkOut: row.record?.checkOutLocal,
                            ),
                            pill: row.lateMonthMinutes > 0
                                ? HrPill(
                                    '${t('التأخير', 'late')} ${hrMinutes(row.lateMonthMinutes)}',
                                    color: DesktopTokens.warning,
                                  )
                                : null,
                          ),
                      ],
                    ),
            ),
          ],
          if (today.canManualEntry) ...[
            const SizedBox(height: DesktopTokens.space40),
            HrSectionHeading(
              t(
                'تسجيل يدوي (قطع إنترنت أو كهربا)',
                'Manual entry (internet or power cut)',
              ),
            ),
            _manualCard(t),
          ],
          if (_settings != null && _settings!.canEditSettings) ...[
            const SizedBox(height: DesktopTokens.space40),
            HrSectionHeading(t('إعدادات الحضور', 'Attendance settings')),
            _settingsCard(t),
          ],
        ],
        const SizedBox(height: DesktopTokens.space40),
        HrSectionHeading(t('طلب تصحيح حضور', 'Punch correction')),
        HrPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              HrNote(
                t(
                  'لو البصمة ما اتسجلتش (كهربا أو إنترنت قطع)، ابعت تصحيح لليوم ده. منسق العمليات هو اللي بيقرر.',
                  'If the punch did not land, send a correction for that day. A coordinator decides it.',
                ),
              ),
              const SizedBox(height: DesktopTokens.space16),
              Wrap(
                spacing: DesktopTokens.space12,
                runSpacing: DesktopTokens.space12,
                crossAxisAlignment: WrapCrossAlignment.end,
                children: [
                  SizedBox(
                    width: 190,
                    child: FinanceField(
                      label: En.tr(Ar.workDate, En.workDate),
                      controller: _date,
                    ),
                  ),
                  SizedBox(
                    width: 140,
                    child: FinanceField(
                      label: En.tr(Ar.checkInAt, En.checkInAt),
                      controller: _in,
                    ),
                  ),
                  SizedBox(
                    width: 140,
                    child: FinanceField(
                      label: En.tr(Ar.checkOutAt, En.checkOutAt),
                      controller: _out,
                    ),
                  ),
                  SizedBox(
                    width: 260,
                    child: FinanceField(
                      label: En.tr(Ar.correctionReason, En.correctionReason),
                      controller: _reason,
                    ),
                  ),
                  HrGoldButton(
                    label: En.tr(Ar.sendCorrection, En.sendCorrection),
                    onPressed: () {
                      final day = _date.text.trim();
                      final reason = _reason.text.trim();
                      if (day.isEmpty || reason.isEmpty) return;
                      unawaited(
                        app.requestCorrection(
                          workDate: day,
                          checkInAt: _in.text.trim().isEmpty
                              ? null
                              : '${day}T${_in.text.trim()}',
                          checkOutAt: _out.text.trim().isEmpty
                              ? null
                              : '${day}T${_out.text.trim()}',
                          reason: reason,
                        ),
                      );
                      _date.clear();
                      _in.clear();
                      _out.clear();
                      _reason.clear();
                    },
                  ),
                ],
              ),
              const SizedBox(height: DesktopTokens.space20),
              const Divider(height: 1, color: DesktopTokens.hairline),
              const SizedBox(height: DesktopTokens.space12),
              // The local queue is here; the server's corrections are not, so
              // with no line the page does not claim there are none.
              if (app.queuedCorrections.isEmpty &&
                  app.corrections.isEmpty &&
                  OfflineScope.isOffline(context))
                const SizedBox.shrink()
              else if (app.queuedCorrections.isEmpty &&
                  app.corrections.isEmpty)
                HrEmpty(En.tr(Ar.noCorrections, En.noCorrections))
              else ...[
                for (final op in app.queuedCorrections)
                  _QueuedCorrection(op: op, arabic: rtl),
                for (final row in app.corrections)
                  _ServerCorrection(row: row, arabic: rtl),
              ],
            ],
          ),
        ),
      ],
      ),
    );
  }
  /// The web's manual register: the day, the reason, one row of two times per
  /// employee, and the one button that saves the whole day.
  Widget _manualCard(String Function(String, String) t) {
    final people = _manualPeople.isEmpty ? _day : _manualPeople;
    return HrPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          HrNote(
            t(
              'اكتب وقت حضور وانصراف كل موظف. بيتسجل كيدوي باسمك والسبب.',
              'Type each person\'s check-in and check-out. It is recorded as manual, under your name, with the reason.',
            ),
          ),
          const SizedBox(height: DesktopTokens.space16),
          Wrap(
            spacing: DesktopTokens.space12,
            runSpacing: DesktopTokens.space12,
            crossAxisAlignment: WrapCrossAlignment.end,
            children: [
              SizedBox(
                width: 190,
                child: FinanceField(
                  label: t('اليوم', 'Day'),
                  controller: _manualDate,
                ),
              ),
              SizedBox(
                width: 300,
                child: FinanceField(
                  label: t('السبب', 'Reason'),
                  controller: _manualReason,
                ),
              ),
              HrGoldButton(
                label: _manualSaving
                    ? t('جارٍ الحفظ...', 'Saving...')
                    : t('احفظ التسجيل اليدوي', 'Save the manual entry'),
                onPressed: _manualSaving ? null : _saveManual,
              ),
            ],
          ),
          if (_manualMessage != null) ...[
            const SizedBox(height: DesktopTokens.space12),
            Text(
              _manualMessage!,
              style: const TextStyle(
                fontSize: 13,
                color: DesktopTokens.accent,
              ),
            ),
          ],
          const SizedBox(height: DesktopTokens.space16),
          for (final person in people)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      person.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: DesktopTokens.ink,
                      ),
                    ),
                  ),
                  const SizedBox(width: DesktopTokens.space12),
                  SizedBox(
                    width: 130,
                    child: FinanceField(
                      label: t('الحضور', 'Check-in'),
                      controller: _manualIn[person.userId]!,
                    ),
                  ),
                  const SizedBox(width: DesktopTokens.space8),
                  SizedBox(
                    width: 130,
                    child: FinanceField(
                      label: t('الانصراف', 'Check-out'),
                      controller: _manualOut[person.userId]!,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  /// The web's settings card, editable: the office network, the saved
  /// networks, the office code and the official hours.
  Widget _settingsCard(String Function(String, String) t) {
    final settings = _settings!;
    final network = settings.networkConfigured
        ? settings.onOfficeNetworkNow
              ? t('متحددة · أنت جوه الشبكة', 'Set · you are on it')
              : t('متحددة · خارج الشبكة', 'Set · not on it')
        : t('مش متحددة', 'Not set');
    return HrPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          HrKeyValue(label: t('شبكة الشركة', 'Office network'), value: network),
          const SizedBox(height: DesktopTokens.space12),
          Wrap(
            spacing: DesktopTokens.space12,
            runSpacing: DesktopTokens.space12,
            children: [
              FinanceButton(
                label: t(
                  'اعتمد الشبكة اللي أنا عليها دلوقتي',
                  'Accept the network I am on now',
                ),
                onPressed: () => setState(() {
                  _addCurrentNetwork = true;
                  _clearNetworks = false;
                  _settingsMessage = null;
                }),
              ),
              FinanceButton(
                label: t('امسح شبكة الشركة', 'Clear the office network'),
                onPressed: () => setState(() {
                  _clearNetworks = true;
                  _addCurrentNetwork = false;
                  _settingsMessage = null;
                }),
              ),
            ],
          ),
          const SizedBox(height: DesktopTokens.space12),
          Text(
            t(
              'العنوان اللي السيرفر شايفه: ${settings.clientIp.isEmpty ? '--' : settings.clientIp}',
              'The address the server sees for you: ${settings.clientIp.isEmpty ? '--' : settings.clientIp}',
            ),
            style: const TextStyle(
              fontSize: 12.5,
              height: 1.6,
              color: DesktopTokens.meta,
            ),
          ),
          const SizedBox(height: DesktopTokens.space12),
          Wrap(
            spacing: DesktopTokens.space12,
            runSpacing: DesktopTokens.space12,
            crossAxisAlignment: WrapCrossAlignment.end,
            children: [
              SizedBox(
                width: 300,
                child: FinanceField(
                  label: t('عنوان المكتب أو البلوك', 'Office address or block'),
                  controller: _networkInput,
                ),
              ),
              FinanceButton(
                label: t('ضيف عنواني الحالي', 'Add my current address'),
                onPressed: settings.clientIp.isEmpty
                    ? null
                    : () => setState(() {
                        _addNetwork = settings.clientIp;
                        _removeNetworkIndex = null;
                        _settingsMessage = null;
                      }),
              ),
              FinanceButton(
                label: t('ضيف الشبكة دي', 'Add this network'),
                onPressed: () => setState(() {
                  final value = _networkInput.text.trim();
                  if (value.isEmpty) return;
                  _addNetwork = value;
                  _removeNetworkIndex = null;
                  _settingsMessage = null;
                }),
              ),
            ],
          ),
          const SizedBox(height: DesktopTokens.space20),
          Text(
            t(
              'كود المكتب: ${settings.officeCodeEnabled ? 'شغال' : 'مقفول'} · الكود بيصلح ${settings.officeCodeSeconds} ثانية',
              'Office code: ${settings.officeCodeEnabled ? 'on' : 'off'} · a code lasts ${settings.officeCodeSeconds} seconds',
            ),
            style: const TextStyle(
              fontSize: 13,
              height: 1.6,
              color: DesktopTokens.secondary,
            ),
          ),
          const SizedBox(height: DesktopTokens.space12),
          Wrap(
            spacing: DesktopTokens.space12,
            runSpacing: DesktopTokens.space12,
            crossAxisAlignment: WrapCrossAlignment.end,
            children: [
              FinanceButton(
                label: settings.officeCodeEnabled
                    ? t('اقفل الكود', 'Switch the code off')
                    : t('شغّل الكود', 'Switch the code on'),
                onPressed: () =>
                    _officeCode({'enabled': !settings.officeCodeEnabled}),
              ),
              SizedBox(
                width: 130,
                child: FinanceField(
                  label: t('ثواني لكل كود', 'Seconds per code'),
                  controller: _codeSeconds,
                  number: true,
                ),
              ),
              FinanceButton(
                label: t(
                  'حدد مدة صلاحية الكود',
                  'Set how long a code lasts',
                ),
                onPressed: () {
                  final seconds = int.tryParse(_codeSeconds.text.trim());
                  if (seconds == null || seconds < 20 || seconds > 300) {
                    setState(
                      () => _settingsMessage =
                          'مدة الكود بين 20 و300 ثانية.',
                    );
                    return;
                  }
                  _officeCode({'seconds': seconds});
                },
              ),
              FinanceButton(
                label: t('كود شاشة جديد', 'New screen key'),
                onPressed: () => _officeCode({'regenerate': true}),
              ),
            ],
          ),
          if (settings.officeScreenKey.isNotEmpty) ...[
            const SizedBox(height: DesktopTokens.space12),
            Text(
              t(
                'كود الشاشة: ${settings.officeScreenKey}',
                'Screen key: ${settings.officeScreenKey}',
              ),
              style: const TextStyle(
                fontSize: 12.5,
                height: 1.6,
                color: DesktopTokens.meta,
              ),
            ),
          ],
          const SizedBox(height: DesktopTokens.space20),
          Text(
            t('الشبكات المحفوظة', 'Saved networks'),
            style: const TextStyle(
              fontSize: 12.5,
              height: 1.6,
              color: DesktopTokens.meta,
            ),
          ),
          const SizedBox(height: DesktopTokens.space8),
          if (settings.networkCount == 0)
            HrEmpty(t('مفيش شبكات محفوظة.', 'No saved networks.'))
          else
            Wrap(
              spacing: DesktopTokens.space8,
              runSpacing: DesktopTokens.space8,
              children: [
                for (var index = 0; index < settings.networkCount; index++)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      HrPill(
                        'Network ${index + 1}',
                        color: _removeNetworkIndex == index
                            ? DesktopTokens.danger
                            : DesktopTokens.secondary,
                      ),
                      const SizedBox(width: 6),
                      FinanceButton(
                        label: t('حذف', 'Delete'),
                        onPressed: () => setState(() {
                          _removeNetworkIndex =
                              _removeNetworkIndex == index ? null : index;
                          _settingsMessage = null;
                        }),
                      ),
                    ],
                  ),
              ],
            ),
          const SizedBox(height: DesktopTokens.space20),
          Wrap(
            spacing: DesktopTokens.space12,
            runSpacing: DesktopTokens.space12,
            crossAxisAlignment: WrapCrossAlignment.end,
            children: [
              SizedBox(
                width: 140,
                child: FinanceField(
                  label: t('بدء', 'Start'),
                  controller: _workStart,
                ),
              ),
              SizedBox(
                width: 140,
                child: FinanceField(
                  label: t('نهاية', 'End'),
                  controller: _workEnd,
                ),
              ),
              HrGoldButton(
                label: _settingsSaving
                    ? t('جارٍ الحفظ...', 'Saving...')
                    : t('احفظ الإعدادات', 'Save the settings'),
                onPressed: _settingsSaving ? null : _saveSettings,
              ),
            ],
          ),
          if (_settingsMessage != null) ...[
            const SizedBox(height: DesktopTokens.space12),
            Text(
              _settingsMessage!,
              style: const TextStyle(
                fontSize: 13,
                color: DesktopTokens.accent,
              ),
            ),
          ],
        ],
      ),
    );
  }

}

/// The card the person opens the page for: today, this month, and the punch.
class _RegisterPanel extends StatelessWidget {
  const _RegisterPanel({
    super.key,
    required this.today,
    required this.settings,
    required this.online,
    required this.punchMessage,
    required this.error,
    required this.arabic,
    required this.onPunch,
  });

  final AttendanceToday today;
  final AttendanceSettings? settings;
  final bool online;
  final String? punchMessage;
  final String? error;
  final bool arabic;
  final Future<void> Function({required bool checkIn}) onPunch;

  /// Whether the button will work, in the web's own words: the company
  /// network is set or not, and whether this PC is on it right now.
  String _networkLine(String Function(String, String) t, bool online) {
    if (!online) {
      return t(
        'مفيش اتصال. البصمة محتاجة السيرفر.',
        'No connection. The punch needs the server.',
      );
    }
    final settings = this.settings;
    if (settings == null) {
      return t(
        'البصمة بتتسجل من شبكة المكتب.',
        'The punch only counts from the office network.',
      );
    }
    if (!settings.networkConfigured) {
      return t(
        'شبكة الشركة: مش متحددة. أي حد يقدر يبصم من أي مكان.',
        'Company network: not set. A punch counts from anywhere.',
      );
    }
    return settings.onOfficeNetworkNow
        ? t(
            'شبكة الشركة: متحددة · أنت جوه الشبكة دلوقتي.',
            'Company network: set · you are on it now.',
          )
        : t(
            'شبكة الشركة: متحددة · أنت مش جوه الشبكة دلوقتي.',
            'Company network: set · you are not on it now.',
          );
  }

  @override
  Widget build(BuildContext context) {
    String t(String ar, String en) => arabic ? ar : en;
    final record = today.record;
    final canCheckIn = record == null;
    final canCheckOut = record != null && record.checkOutLocal == null;
    final label = canCheckIn
        ? En.tr(Ar.punchIn, En.punchIn)
        : canCheckOut
        ? En.tr(Ar.punchOut, En.punchOut)
        : t('تم تسجيل اليوم', 'Today is recorded');

    return HrPanel(
      title: t('سجل الحضور', 'Attendance register'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          HrKeyValue(
            label: t('النهارده', 'Today'),
            value: hrDay(today.workDate),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    t('الحضور', 'Check-in'),
                    style: const TextStyle(
                      color: DesktopTokens.meta,
                      fontSize: 14,
                      height: 1.5,
                    ),
                  ),
                ),
                const SizedBox(width: DesktopTokens.space16),
                HrSpanText(
                  checkIn: record?.checkInLocal,
                  checkOut: record?.checkOutLocal,
                  color: DesktopTokens.ink,
                  size: 15,
                ),
              ],
            ),
          ),
          HrKeyValue(
            label: t('تأخير الشهر', "Month's lateness"),
            value: hrMinutes(today.lateMonthMinutes),
            valueColor: today.lateMonthMinutes > 0
                ? DesktopTokens.warning
                : DesktopTokens.ink,
            bold: true,
          ),
          const SizedBox(height: DesktopTokens.space16),
          HrGoldButton(
            label: label,
            expand: true,
            height: 52,
            onPressed: (!online || (!canCheckIn && !canCheckOut))
                ? null
                : () => unawaited(
                    onPunch(checkIn: canCheckIn),
                  ),
          ),
          const SizedBox(height: DesktopTokens.space12),
          Row(
            children: [
              Icon(
                online ? Icons.wifi : Icons.wifi_off,
                size: 14,
                color: online ? DesktopTokens.meta : DesktopTokens.warning,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  _networkLine(t, online),
                  style: const TextStyle(
                    color: DesktopTokens.meta,
                    fontSize: 12.5,
                    height: 1.5,
                  ),
                ),
              ),
            ],
          ),
          if (punchMessage == 'punch-ok') ...[
            const SizedBox(height: DesktopTokens.space12),
            HrStrip(
              text: En.tr(Ar.punchDone, En.punchDone),
              color: DesktopTokens.success,
              icon: Icons.check_circle_outline,
            ),
          ],
          if (error != null) ...[
            const SizedBox(height: DesktopTokens.space12),
            HrStrip(
              text: arAppMessage(error),
              color: DesktopTokens.danger,
              icon: Icons.error_outline,
            ),
          ],
        ],
      ),
    );
  }
}

/// One day, drawn the way the web draws it: the date, the span, and the late
/// line underneath when there is one.
class _DayCard extends StatelessWidget {
  const _DayCard({required this.record, required this.arabic});

  final AttendanceRecord record;
  final bool arabic;

  @override
  Widget build(BuildContext context) {
    String t(String ar, String en) => arabic ? ar : en;
    return HrPanel(
      padding: const EdgeInsets.all(DesktopTokens.space20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          HrRow(
            title: hrDay(record.workDate),
            trailingWidget: HrSpanText(
              checkIn: record.checkInLocal,
              checkOut: record.checkOutLocal,
            ),
            pill: record.isManual
                ? HrPill(
                    t('يدوي', 'manual'),
                    color: DesktopTokens.info,
                  )
                : null,
            padding: EdgeInsets.zero,
          ),
          if (record.lateMinutes > 0) ...[
            const SizedBox(height: DesktopTokens.space12),
            HrStrip(
              text: t(
                'متأخرين ${record.lateMinutes} دقيقة',
                '${record.lateMinutes} minutes late',
              ),
              color: DesktopTokens.warning,
            ),
          ],
          if (record.overtimeMinutes > 0) ...[
            const SizedBox(height: DesktopTokens.space8),
            HrStrip(
              text: t(
                'أوفر تايم ${hrMinutes(record.overtimeMinutes)}',
                'Overtime ${hrMinutes(record.overtimeMinutes)}',
              ),
              color: DesktopTokens.success,
            ),
          ],
          if (record.isManual && record.manualReason != null) ...[
            const SizedBox(height: DesktopTokens.space8),
            HrNote(record.manualReason!),
          ],
        ],
      ),
    );
  }
}

class _QueuedCorrection extends StatelessWidget {
  const _QueuedCorrection({required this.op, required this.arabic});
  final OutboxOp op;
  final bool arabic;

  @override
  Widget build(BuildContext context) {
    final body =
        (op.payload['body'] as Map?)?.cast<String, dynamic>() ?? const {};
    final label = switch (op.state) {
      'applied' || 'duplicate' => En.tr(Ar.sent, En.sent),
      'conflict' => Ar.conflict,
      'rejected' => Ar.refused,
      _ => Ar.waiting,
    };
    return HrRow(
      title: hrDay(body['work_date'] as String?),
      subtitle: (body['reason'] as String?) ?? '',
      trailing: '',
      pill: HrPill(
        label,
        color: op.isRefused ? DesktopTokens.danger : DesktopTokens.warning,
      ),
    );
  }
}

class _ServerCorrection extends StatelessWidget {
  const _ServerCorrection({required this.row, required this.arabic});
  final Map<String, dynamic> row;
  final bool arabic;

  @override
  Widget build(BuildContext context) {
    final status = row['status'] as String?;
    final color = switch (status) {
      'approved' => DesktopTokens.success,
      'rejected' => DesktopTokens.danger,
      _ => DesktopTokens.warning,
    };
    final note = (row['decide_note'] as String?) ?? '';
    return HrRow(
      title: hrDay(row['work_date'] as String?),
      subtitle: note.isEmpty ? (row['reason'] as String?) : note,
      trailing: '',
      pill: HrPill(arCorrectionStatus(status), color: color),
    );
  }
}
