// Keep Material aligned with the application dependency.
// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import '../../design/desktop_tokens.dart';
import '../../page_api.dart';
import '../finance/finance_widgets.dart';
import '../offline/offline_copy.dart';
import '../offline/offline_notice.dart';
import 'attendance_register_data.dart';

/// The attendance register sheet behind the attendance page's door: the day
/// the web draws at `/attendance/register`, read from the same two endpoints.
///
/// Nothing here is computed twice. The counters are the filters, the row state
/// comes from [AttendanceRegisterRules], and the month's late figure is the
/// server's own number. What the desktop does not do yet is said on the page
/// instead of being drawn as if it worked: the Excel file and the one-tap
/// network approval are named gaps, not silent buttons.
class AttendanceRegisterScreen extends StatefulWidget {
  const AttendanceRegisterScreen({
    super.key,
    required this.api,
    this.arabic = true,
    this.initialDay,
    this.now,
  });

  final PageApi api;

  /// Which words the page uses. Kept apart from the layout direction on
  /// purpose: this sheet is left to right in both languages, so direction can
  /// no longer be asked to answer "is this Arabic".
  final bool arabic;

  /// The day the sheet opens on. Defaults to today.
  final DateTime? initialDay;

  /// The clock, injectable so a test can pin "today" and the 18:00 rule.
  final DateTime Function()? now;

  @override
  State<AttendanceRegisterScreen> createState() =>
      _AttendanceRegisterScreenState();
}

class _AttendanceRegisterScreenState extends State<AttendanceRegisterScreen> {
  late DateTime _day = _dateOnly(widget.initialDay ?? _now());
  AttendanceDaySheet? _sheet;
  AttendanceDayRecords _records = const AttendanceDayRecords.empty();
  bool _loading = true;
  bool _failed = false;
  bool _recordsFailed = false;
  String? _notice;
  bool _noticeBad = false;
  AttendanceFilter? _filter;
  int _tab = 0;
  int _generation = 0;

  DateTime _now() => (widget.now ?? DateTime.now)();

  static DateTime _dateOnly(DateTime value) =>
      DateTime(value.year, value.month, value.day);

  bool get _isToday => _day == _dateOnly(_now());

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final generation = ++_generation;
    setState(() {
      _loading = true;
      _failed = false;
      _recordsFailed = false;
      _notice = null;
    });
    final key = _iso(_day);
    final day = await widget.api.get(
      '/attendance/day',
      query: {'work_date': key},
    );
    if (!mounted || generation != _generation) return;
    final sheet = day.ok ? AttendanceDaySheet.fromJson(day.json) : null;
    if (sheet == null) {
      setState(() {
        _loading = false;
        _failed = true;
        _sheet = null;
        _records = const AttendanceDayRecords.empty();
      });
      return;
    }
    // The day's records carry the note counts and the refused punches. A
    // failure here must never hide the register itself.
    final records = await widget.api.get(
      '/attendance/day-records',
      query: {'work_date': key},
    );
    if (!mounted || generation != _generation) return;
    setState(() {
      _loading = false;
      _sheet = sheet;
      _records = records.ok
          ? (AttendanceDayRecords.fromJson(records.json) ??
                const AttendanceDayRecords.empty())
          : const AttendanceDayRecords.empty();
      _recordsFailed = !records.ok;
    });
  }

  Future<void> _shift(int days) async {
    final next = _day.add(Duration(days: days));
    if (next.isAfter(_dateOnly(_now()))) return;
    setState(() => _day = next);
    await _load();
  }

  Future<void> _pickDay() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _day,
      firstDate: DateTime(2024),
      lastDate: _dateOnly(_now()),
      helpText: _t('اختار يوم', 'Pick a day'),
    );
    if (picked == null || !mounted) return;
    setState(() => _day = _dateOnly(picked));
    await _load();
  }

  Future<void> _goToday() async {
    setState(() => _day = _dateOnly(_now()));
    await _load();
  }

  String _t(String ar, String en) => widget.arabic ? ar : en;

  static String _iso(DateTime day) =>
      '${day.year.toString().padLeft(4, '0')}-'
      '${day.month.toString().padLeft(2, '0')}-'
      '${day.day.toString().padLeft(2, '0')}';

  static const _weekdays = [
    'الأحد',
    'الاتنين',
    'الثلاثاء',
    'الأربعاء',
    'الخميس',
    'الجمعة',
    'السبت',
  ];
  static const _months = [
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

  String get _dayLine =>
      '${_weekdays[_day.weekday % 7]} ${_day.day} ${_months[_day.month - 1]} ${_day.year}';

  String get _shortDay => '${_day.day} ${_months[_day.month - 1]}';

  List<AttendanceEmployee> get _rows => _sheet?.employees ?? const [];

  List<AttendanceEmployee> get _shown {
    final filter = _filter;
    if (filter == null) return _rows;
    final now = _now();
    return _rows
        .where(
          (employee) => AttendanceRegisterRules.matches(
            employee,
            _records.forEmployee(employee.userId),
            filter,
            isToday: _isToday,
            now: now,
          ),
        )
        .toList();
  }

  int _count(AttendanceFilter filter) {
    final now = _now();
    return _rows
        .where(
          (employee) => AttendanceRegisterRules.matches(
            employee,
            _records.forEmployee(employee.userId),
            filter,
            isToday: _isToday,
            now: now,
          ),
        )
        .length;
  }

  void _exportUnavailable() => setState(() {
    _noticeBad = false;
    _notice = _t(
      'تصدير إكسل لسه مش متاح في نسخة ويندوز.',
      'The Excel export is not available on Windows yet.',
    );
  });

  /// The sheet reads left to right: name column first, then the date, then in,
  /// out and the rest — while every word stays Arabic.
  ///
  /// That is Hisham's own instruction for this page, dated 7 December 2026 and
  /// written down in the web's markup
  /// (web-erp/Features/Attendance/Pages/AttendanceRegister.razor: "this page
  /// reads left to right -- name column first, then the date, then in, out and
  /// the rest -- while every word stays Arabic. Direction of the layout only;
  /// nothing about the language changed."), and the live page draws it that
  /// way. Do not "fix" this back to the shell's right-to-left: the direction
  /// is the decision, not an accident.
  @override
  Widget build(BuildContext context) {
    final arabic = widget.arabic;
    return Directionality(
      textDirection: TextDirection.ltr,
      child: FinancePageBody(
      eyebrow: _t('الأفراد', 'People'),
      title: _t('حضور وانصراف', 'Attendance in and out'),
      description: _dayLine,
      children: [
        _controls(arabic),
        if (_notice != null) ...[
          const SizedBox(height: 12),
          Text(
            _notice!,
            style: _style(
              context,
              14,
              bold: true,
              color: _noticeBad ? DesktopTokens.danger : DesktopTokens.meta,
            ),
          ),
        ],
        const SizedBox(height: 20),
        if (_failed)
          _failedState(context)
        else if (_loading)
          _loadingState(context)
        else ...[
          _counters(context, arabic),
          const SizedBox(height: 14),
          _tabs(context, arabic),
          const SizedBox(height: 18),
          if (_tab == 0)
            _sheetPanel(context, arabic)
          else
            _attemptsPanel(context, arabic),
        ],
      ],
      ),
    );
  }
  Widget _controls(bool arabic) => Wrap(
    spacing: DesktopTokens.space8,
    runSpacing: DesktopTokens.space8,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      FinanceButton(
        label: _t('اليوم السابق', 'Previous day'),
        onPressed: _loading ? null : () => _shift(-1),
      ),
      _dayField(arabic),
      FinanceButton(
        label: _t('اليوم التالي', 'Next day'),
        onPressed: _loading || _isToday ? null : () => _shift(1),
      ),
      if (!_isToday)
        FinanceButton(label: _t('اليوم', 'Day'), onPressed: _goToday),
      if (_sheet?.canExport == true) _exportButton(arabic),
    ],
  );

  /// The day control: the date it is showing, in gold, opening the calendar.
  Widget _dayField(bool arabic) => Semantics(
    button: true,
    label: _t('اختار يوم', 'Pick a day'),
    child: InkWell(
      onTap: _loading ? null : _pickDay,
      borderRadius: BorderRadius.circular(DesktopTokens.radiusField),
      child: Container(
        height: 48,
        padding: const EdgeInsets.symmetric(horizontal: DesktopTokens.space16),
        decoration: BoxDecoration(
          color: DesktopTokens.overlay,
          borderRadius: BorderRadius.circular(DesktopTokens.radiusField),
          border: Border.all(color: DesktopTokens.controlEdge),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.calendar_today_outlined,
              size: 16,
              color: DesktopTokens.meta,
            ),
            const SizedBox(width: DesktopTokens.space8),
            Text(
              '${_day.day} ${_months[_day.month - 1]} ${_day.year}',
              style: _style(
                context,
                15,
                bold: true,
                color: DesktopTokens.accentStrong,
              ),
            ),
          ],
        ),
      ),
    ),
  );

  /// Where the web puts it, in the web's words - but drawn second, not gold.
  ///
  /// The export is a stated gap: the web builds a multi-sheet workbook in the
  /// browser and this build has no workbook writer. A primary button that
  /// cannot produce a file would be the brightest thing on the page and would
  /// fail the first time it is pressed, so the control keeps the web's label
  /// and the reason, and nothing about it promises a file.
  Widget _exportButton(bool arabic) {
    final reason = _t(
      'تصدير إكسل لسه مش متاح في نسخة ويندوز.',
      'The Excel export is not available on Windows yet.',
    );
    return Tooltip(
      message: reason,
      waitDuration: const Duration(milliseconds: 400),
      child: OutlinedButton.icon(
        style: OutlinedButton.styleFrom(
          backgroundColor: DesktopTokens.raised,
          foregroundColor: DesktopTokens.meta,
          minimumSize: const Size(0, 48),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(11),
          ),
          side: const BorderSide(color: DesktopTokens.hairline),
          textStyle: _style(context, 15, bold: true),
        ),
        onPressed: _exportUnavailable,
        icon: const Icon(Icons.download_outlined, size: 18),
        label: Text(_t('تصدير إكسل', 'Export Excel')),
      ),
    );
  }

  Widget _counters(BuildContext context, bool arabic) {
    final tiles = <(AttendanceFilter, String)>[
      (AttendanceFilter.present, _t('حضر', 'Present')),
      (AttendanceFilter.late, _t('متأخر', 'Late count')),
      (AttendanceFilter.absent, _t('غايب', 'Absent')),
      (AttendanceFilter.manual, _t('يدوي', 'Manual')),
      (AttendanceFilter.notYet, _t('لسه مسجلش', 'Not registered yet')),
    ];
    return Row(
      children: [
        for (var i = 0; i < tiles.length; i++) ...[
          if (i > 0) const SizedBox(width: DesktopTokens.space8),
          Expanded(
            child: _counterTile(
              filter: tiles[i].$1,
              label: tiles[i].$2,
              count: _count(tiles[i].$1),
            ),
          ),
        ],
      ],
    );
  }

  /// One counter, which is also the day's filter: pressing it narrows the
  /// list to exactly the people it counted.
  Widget _counterTile({
    required AttendanceFilter filter,
    required String label,
    required int count,
  }) {
    final on = _filter == filter;
    return Semantics(
      button: true,
      selected: on,
      label: '$label $count',
      child: InkWell(
        onTap: () => setState(() => _filter = on ? null : filter),
        borderRadius: BorderRadius.circular(DesktopTokens.radiusSmall),
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: DesktopTokens.space8,
            vertical: DesktopTokens.space12,
          ),
          decoration: BoxDecoration(
            color: on ? DesktopTokens.accentSoft : DesktopTokens.raised,
            borderRadius: BorderRadius.circular(DesktopTokens.radiusSmall),
            border: Border.all(
              color: on ? DesktopTokens.accent : DesktopTokens.hairline,
            ),
          ),
          child: Column(
            children: [
              Text(
                '$count',
                style: _style(
                  context,
                  22,
                  bold: true,
                  color: on ? DesktopTokens.accent : DesktopTokens.ink,
                ).copyWith(
                  fontFeatures: const [FontFeature.tabularFigures()],
                  height: 1.2,
                ),
              ),
              const SizedBox(height: DesktopTokens.space4),
              Text(
                label,
                textAlign: TextAlign.center,
                style: _style(
                  context,
                  13,
                  color: on ? DesktopTokens.accent : DesktopTokens.meta,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// The two halves of the sheet, one day picker over both: the punches that
  /// counted, and the attempts that did not.
  Widget _tabs(BuildContext context, bool arabic) => Row(
    children: [
      Expanded(child: _tabButton(0, _t('الحضور المسجل', 'Recorded punches'))),
      const SizedBox(width: DesktopTokens.space8),
      Expanded(
        child: _tabButton(
          1,
          _records.attempts.isEmpty
              ? _t('محاولات فاشلة', 'Failed attempts')
              : '${_t('محاولات فاشلة', 'Failed attempts')} ${_records.attempts.length}',
        ),
      ),
    ],
  );

  Widget _tabButton(int index, String label) {
    final on = _tab == index;
    return Material(
      color: on ? DesktopTokens.accentSoft : DesktopTokens.raised,
      borderRadius: BorderRadius.circular(DesktopTokens.radiusField),
      child: InkWell(
        onTap: () => setState(() => _tab = index),
        borderRadius: BorderRadius.circular(DesktopTokens.radiusField),
        child: Container(
          height: 46,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(DesktopTokens.radiusField),
            border: Border.all(
              color: on ? DesktopTokens.accent : DesktopTokens.hairline,
            ),
          ),
          child: Text(
            label,
            style: _style(
              context,
              14,
              bold: true,
              color: on ? DesktopTokens.accent : DesktopTokens.secondary,
            ),
          ),
        ),
      ),
    );
  }
  Widget _loadingState(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 48),
    child: Center(
      child: Text(
        _t('جارٍ التحميل...', 'Loading...'),
        style: _style(context, 15, color: DesktopTokens.meta),
      ),
    ),
  );

  /// The register could not be read. It says so, and offers the read again;
  /// it never draws an empty day as if nobody had punched.
  Widget _failedState(BuildContext context) => FinanceSurface(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // With no line the register was never asked, so the page does not say
        // the server refused it: the shared body says the data is not on this
        // machine and where it is.
        if (OfflineScope.isOffline(context)) ...[
          OfflineEmptyBody(
            arabic: Directionality.of(context) == TextDirection.rtl,
            kind: OfflineClass.notCarried,
          ),
          const SizedBox(height: DesktopTokens.space16),
        ],
        Text(
          _t(
            'مش قادر أقرأ سجل اليوم من السيرفر.',
            "The day's register could not be read from the server.",
          ),
          style: _style(context, 16, bold: true),
        ),
        const SizedBox(height: DesktopTokens.space8),
        Text(
          _t(
            'الصفحة ما بترسمش يوم فاضي على إن محدش بصم.',
            'Nothing is drawn as an empty day; there is nothing to show yet.',
          ),
          style: _style(context, 14, color: DesktopTokens.meta),
        ),
        const SizedBox(height: DesktopTokens.space16),
        FinanceButton(label: _t('جرّب تاني', 'Try again'), onPressed: _load),
      ],
    ),
  );

  Widget _sheetPanel(BuildContext context, bool arabic) {
    final rows = _shown;
    return FinanceSurface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _headerRow(context, const [
            (34, 'الموظف', 'Employee'),
            (14, 'التاريخ', 'Date'),
            (11, 'وصول', 'In column'),
            (11, 'انصراف', 'Out column'),
            (13, 'تأخير الشهر', 'Month late'),
            (17, '', ''),
          ]),
          const SizedBox(height: DesktopTokens.space8),
          if (rows.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 40),
              child: Center(
                child: Text(
                  _filter == null
                      ? _t('مفيش حد في اليوم ده.', 'Nobody on this day.')
                      : _t(
                          'مفيش حد في الفلتر ده النهارده.',
                          'Nobody matches this filter today.',
                        ),
                  style: _style(context, 15, color: DesktopTokens.meta),
                ),
              ),
            )
          else
            for (var i = 0; i < rows.length; i++) ...[
              if (i > 0)
                const Divider(height: 1, color: DesktopTokens.hairline),
              _employeeRow(context, rows[i], arabic),
            ],
        ],
      ),
    );
  }

  Widget _attemptsPanel(BuildContext context, bool arabic) {
    final attempts = [..._records.attempts]
      ..sort((a, b) => (b.recordedAt ?? b.at).compareTo(a.recordedAt ?? a.at));
    final names = {
      for (final employee in _rows) employee.userId: employee.name,
    };
    return FinanceSurface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_recordsFailed)
            Padding(
              padding: const EdgeInsets.only(bottom: DesktopTokens.space12),
              child: Text(
                _t(
                  'سجلات اليوم ما اتقريتش، فالمحاولات مش معروضة.',
                  "The day's records could not be read, so the attempts are not shown.",
                ),
                style: _style(context, 14, color: DesktopTokens.meta),
              ),
            ),
          _headerRow(context, const [
            (30, 'الموظف', 'Employee'),
            (14, 'الوقت', 'Time'),
            (26, 'العنوان', 'Address'),
            (30, 'السبب', 'Reason'),
          ]),
          const SizedBox(height: DesktopTokens.space8),
          if (attempts.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 40),
              child: Center(
                child: Text(
                  _t(
                    'مفيش محاولات فاشلة في اليوم ده.',
                    'No failed attempts on this day.',
                  ),
                  style: _style(context, 15, color: DesktopTokens.meta),
                ),
              ),
            )
          else
            for (var i = 0; i < attempts.length; i++) ...[
              if (i > 0)
                const Divider(height: 1, color: DesktopTokens.hairline),
              _attemptRow(
                context,
                attempts[i],
                names[attempts[i].userId] ?? '#${attempts[i].userId}',
              ),
            ],
        ],
      ),
    );
  }

  /// One cell, with the gap the web's table keeps between columns: without
  /// it an address and the reason beside it read as one run of text.
  Widget _cell(int flex, Widget child) => Expanded(
    flex: flex,
    child: Padding(
      padding: const EdgeInsetsDirectional.only(end: 14),
      child: child,
    ),
  );

  Widget _headerRow(
    BuildContext context,
    List<(int, String, String)> columns,
  ) => Row(
    children: [
      for (final column in columns)
        _cell(
          column.$1,
          Text(
            _t(column.$2, column.$3),
            style: _style(context, 12, bold: true, color: DesktopTokens.meta),
          ),
        ),
    ],
  );
  Widget _employeeRow(
    BuildContext context,
    AttendanceEmployee employee,
    bool arabic,
  ) {
    final records = _records.forEmployee(employee.userId);
    final punch = employee.punch;
    final state = AttendanceRegisterRules.state(
      employee,
      records,
      isToday: _isToday,
      now: _now(),
    );
    final worked = AttendanceRegisterRules.worked(punch);
    final notRecorded = _t('البصمة متسجلتش', 'Punch not recorded');
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: DesktopTokens.space12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _cell(
            34,
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _avatar(context, employee.name),
                const SizedBox(width: DesktopTokens.space12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        employee.name,
                        style: _style(context, 15, bold: true),
                      ),
                      const SizedBox(height: DesktopTokens.space4),
                      Wrap(
                        spacing: DesktopTokens.space8,
                        runSpacing: DesktopTokens.space4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          if (worked.isNotEmpty)
                            Text(
                              worked,
                              style: _style(
                                context,
                                12,
                                color: DesktopTokens.meta,
                              ).copyWith(
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ..._stateChips(context, state, punch),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          _cell(
            14,
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(_shortDay, style: _style(context, 13)),
                const SizedBox(height: DesktopTokens.space4),
                Text(
                  '${_t('الحضور', 'Arrival')}: ${punch?.checkInLocal ?? notRecorded}',
                  style: _style(context, 11, color: DesktopTokens.meta),
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(
                    '${_t('الانصراف', 'Departure')}: ${punch?.checkOutLocal ?? notRecorded}',
                    style: _style(context, 11, color: DesktopTokens.meta),
                  ),
                ),
              ],
            ),
          ),
          _cell(
            11,
            Text(
              punch?.checkInLocal ?? notRecorded,
              style: _style(context, 13),
            ),
          ),
          _cell(
            11,
            Text(
              punch?.checkOutLocal ?? notRecorded,
              style: _style(context, 13),
            ),
          ),
          _cell(
            13,
            Text(
              AttendanceRegisterRules.late(
                employee.lateMonthMinutes,
                arabic: arabic,
              ),
              style: _style(context, 13, bold: true).copyWith(
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          _cell(
            17,
            records.isEmpty
                ? const SizedBox.shrink()
                : Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: _noteButton(context, employee, records.length),
                  ),
          ),
        ],
      ),
    );
  }

  List<Widget> _stateChips(
    BuildContext context,
    AttendanceRowState state,
    AttendancePunch? punch,
  ) {
    final chips = <Widget>[];
    switch (state) {
      case AttendanceRowState.present:
        chips.add(_chip(context, _t('حضر', 'Present'), DesktopTokens.success));
      case AttendanceRowState.late:
        chips.add(
          _chip(
            context,
            '${_t('متأخرين', 'Late')} ${punch?.lateMinutes ?? 0}${_t('د', 'm')}',
            DesktopTokens.warning,
          ),
        );
      case AttendanceRowState.absent:
        chips.add(_chip(context, _t('غايب', 'Absent'), DesktopTokens.danger));
      case AttendanceRowState.notYet:
        // Neutral, not a warning: the web draws this state in the quiet chip,
        // because nothing is wrong yet — the day is simply not over.
        chips.add(
          _chip(
            context,
            _t('لسه مسجلش', 'Not registered yet'),
            DesktopTokens.meta,
          ),
        );
      case AttendanceRowState.leave:
        chips.add(_chip(context, _t('إجازة', 'Leave'), DesktopTokens.info));
    }
    if (punch != null && punch.overtimeMinutes > 0) {
      chips.add(
        _chip(
          context,
          '${_t('وقت إضافي', 'Overtime')} ${punch.overtimeMinutes}${_t('د', 'm')}',
          DesktopTokens.success,
        ),
      );
    }
    if (punch != null && punch.offNetwork) {
      chips.add(
        _chip(context, _t('خارج الشبكة', 'Off network'), DesktopTokens.warning),
      );
    }
    if (punch != null && punch.isManual) {
      chips.add(_chip(context, _t('إدخال يدوي', 'Manual entry'), DesktopTokens.info));
      final reason = punch.manualReason;
      if (reason != null && reason.isNotEmpty) {
        chips.add(_chip(context, reason, DesktopTokens.info));
      }
    }
    return chips;
  }

  Widget _chip(BuildContext context, String text, Color color) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
    decoration: BoxDecoration(
      color: color.withValues(alpha: .14),
      borderRadius: BorderRadius.circular(999),
    ),
    child: Text(text, style: _style(context, 11, bold: true, color: color)),
  );

  Widget _avatar(BuildContext context, String name) => Container(
    width: 34,
    height: 34,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: DesktopTokens.overlay,
      border: Border.all(color: DesktopTokens.accent),
    ),
    child: Text(
      name.trim().isEmpty ? '?' : name.trim().substring(0, 1),
      style: _style(context, 14, bold: true, color: DesktopTokens.accent),
    ),
  );

  Widget _noteButton(
    BuildContext context,
    AttendanceEmployee employee,
    int count,
  ) => OutlinedButton(
    style: OutlinedButton.styleFrom(
      minimumSize: const Size(0, 32),
      padding: const EdgeInsets.symmetric(horizontal: 10),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
      side: const BorderSide(color: DesktopTokens.accent),
      foregroundColor: DesktopTokens.accent,
      textStyle: _style(context, 12, bold: true),
    ),
    onPressed: () => _openNotes(employee),
    child: Text('${_t('ملاحظة', 'Note')} $count'),
  );

  Widget _attemptRow(
    BuildContext context,
    AttendanceAttempt attempt,
    String name,
  ) => Padding(
    padding: const EdgeInsets.symmetric(vertical: DesktopTokens.space12),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _cell(30, Text(name, style: _style(context, 14))),
        _cell(
          14,
          Text(
            attempt.at,
            style: _style(context, 13).copyWith(
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
        _cell(
          26,
          // The address itself reads left to right; the column already does.
          Text(
            attempt.ip,
            style: _style(context, 13, color: DesktopTokens.secondary),
          ),
        ),
        _cell(
          30,
          Text(
            attempt.text ?? _t('خارج شبكة الشركة', 'Outside the company network'),
            style: _style(context, 13, color: DesktopTokens.meta),
          ),
        ),
      ],
    ),
  );

  Future<void> _openNotes(AttendanceEmployee employee) async {
    final records = _records.forEmployee(employee.userId);
    await showDialog<void>(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: Colors.transparent,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: FinanceSurface(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(employee.name, style: _style(context, 17, bold: true)),
                const SizedBox(height: DesktopTokens.space4),
                Text(
                  '${_t('سجلات اليوم', "The day's records")} · $_shortDay',
                  style: _style(context, 13, color: DesktopTokens.meta),
                ),
                const SizedBox(height: DesktopTokens.space16),
                for (final record in records)
                  Padding(
                    padding: const EdgeInsets.only(bottom: DesktopTokens.space12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _kindLabel(record.kind),
                          style: _style(
                            context,
                            13,
                            bold: true,
                            color: DesktopTokens.accent,
                          ),
                        ),
                        if (_detail(record).isNotEmpty)
                          Text(
                            _detail(record),
                            style: _style(context, 13, color: DesktopTokens.secondary),
                          ),
                      ],
                    ),
                  ),
                const SizedBox(height: DesktopTokens.space8),
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: FinanceButton(
                    label: _t('إغلاق', 'Close'),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _kindLabel(String kind) => switch (kind) {
    'leave' => _t('إجازة', 'Leave'),
    'late_permission' => _t('إذن تأخير', 'Late permission'),
    'overtime' => _t('وقت إضافي', 'Overtime'),
    'manual' => _t('إدخال يدوي', 'Manual entry'),
    'late' => _t('تأخير في الحضور', 'Late arrival'),
    _ => _t('ملاحظة', 'Note'),
  };

  /// The record's own words, then its numbers, in the web's order.
  String _detail(AttendanceDayRecord record) {
    final parts = <String>[];
    final text = record.text;
    if (text != null && text.isNotEmpty) parts.add(text);
    final minutes = record.minutes;
    if (minutes != null && minutes > 0) {
      parts.add('$minutes${_t('د', 'm')}');
    }
    final hours = record.hours;
    if (hours != null && hours > 0) {
      parts.add('${hours.toStringAsFixed(1).replaceAll('.0', '')}${_t('س', 'h')}');
    }
    return parts.join(' · ');
  }
}

/// The page's one text style.
///
/// The line height is left to the font on purpose. A fixed multiplier (1.5 was
/// the first try) makes a line box shorter than Cairo's own ascent and
/// descent, and Arabic letters whose tails drop below the baseline — ح, ر, ي —
/// were cut flat along the bottom of the box. Latin digits never showed it, so
/// the first frames looked almost right. Do not put a multiplier back here
/// without looking at a word with a descender in it.
TextStyle _style(
  BuildContext context,
  double size, {
  bool bold = false,
  Color? color,
}) {
  final theme = Theme.of(context);
  return (theme.textTheme.bodyMedium ?? const TextStyle()).copyWith(
    fontSize: size,
    fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
    color: color ?? theme.colorScheme.onSurface,
  );
}
