// Keep the same Material import as the application dependency.
// ignore_for_file: deprecated_member_use

/// The `/my-day` page: the web's أعمال اليوم.
///
/// The web draws one card here rather than a page head - the eyebrow ورك ستيشن,
/// the title أعمال اليوم, and one sentence that says what the card is showing.
/// When nothing is due it says so and counts the open tasks that carry no due
/// date, because those are the ones this page cannot show until someone sets a
/// date on them.
///
/// The rows are the signed-in person's own tasks that are due today or already
/// late, read from `GET /internal/tasks` - the same endpoint the Home page's
/// "next up" card reads, so the two screens can never disagree about a date.
/// A task whose performer is not this person, or that is closed, cancelled or
/// still a draft, is not on this page.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:gempire_sync/gempire_sync.dart';

import '../../design/desktop_tokens.dart';
import '../../page_api.dart';
import '../finance/finance_reader.dart';
import '../finance/finance_widgets.dart';
import '../hr/hr_widgets.dart';
import '../performance/performance_data.dart';

class MyDayPage extends StatefulWidget {
  const MyDayPage({
    super.key,
    required this.api,
    this.userId,
    this.now,
    this.onUnauthorized,
  });

  final PageApi api;

  /// The signed-in account. Null before sign-in, and then the page has no
  /// person to draw work for and says so instead of listing everyone's tasks.
  final int? userId;

  /// The clock, injectable so a test can pin the day.
  final DateTime Function()? now;
  final VoidCallback? onUnauthorized;

  @override
  State<MyDayPage> createState() => _MyDayPageState();
}

class _MyDayPageState extends State<MyDayPage> {
  final _reader = FinanceReader<(ApiResult, List<_DayTask>?, int?)>();

  DateTime _now() => (widget.now ?? DateTime.now)();

  @override
  void initState() {
    super.initState();
    _read();
  }

  @override
  void didUpdateWidget(covariant MyDayPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.api, widget.api) ||
        oldWidget.userId != widget.userId) {
      _read();
    }
  }

  @override
  void dispose() {
    _reader.dispose();
    super.dispose();
  }

  Future<void> _read() async {
    final api = widget.api;
    final me = widget.userId;
    final now = _now();
    await _reader.load(() async {
      if (me == null) {
        // No account: nothing was asked of the server, and the page must not
        // look like a person with an empty day.
        return (const ApiResult.offline(), null, null);
      }
      final result = await api.get(
        '/internal/tasks',
        query: const {'page_size': '100'},
      );
      final rows = result.ok ? envelopeItems(result.json) : null;
      if (rows == null) return (result, null, null);
      final mine = <_DayTask>[
        for (final row in rows)
          if (_DayTask.tryFromJson(row) case final task?)
            if (task.isMine(me)) task,
      ];
      final due = [
        for (final task in mine)
          if (task.isActive && task.isDue(now)) task,
      ]..sort(_DayTask.byDueDate);
      final undated = mine
          .where((task) => task.isActive && task.dueDate == null)
          .length;
      return (result, due, undated);
    });
    if (mounted &&
        identical(api, widget.api) &&
        _reader.value?.$1.kind == ApiResultKind.unauthorized) {
      widget.onUnauthorized?.call();
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _reader,
    builder: (context, _) {
      final arabic = Directionality.of(context) == TextDirection.rtl;
      String t(String ar, String en) => arabic ? ar : en;
      final answer = _reader.value?.$1;
      if (answer?.kind == ApiResultKind.locked ||
          answer?.kind == ApiResultKind.unauthorized) {
        return const SizedBox.shrink();
      }
      final loading = _reader.status == FinanceReadStatus.loading;
      final due = _reader.value?.$2;
      final undated = _reader.value?.$3;

      return Material(
        color: DesktopTokens.canvas,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(38, 58, 38, 49),
          child: FinancePanel(
            eyebrow: t('ورك ستيشن', 'Workstation'),
            title: t('أعمال اليوم', 'My day'),
            child: _body(t, loading, due, undated),
          ),
        ),
      );
    },
  );

  Widget _body(
    String Function(String, String) t,
    bool loading,
    List<_DayTask>? due,
    int? undated,
  ) {
    if (loading && due == null) {
      return Text(
        t('جارٍ تحميل أعمال اليوم...', "Loading today's work..."),
        style: const TextStyle(color: DesktopTokens.meta, fontSize: 13.5),
      );
    }
    if (due == null) {
      return Text(
        t(
          'تعذّر تحميل أعمال اليوم.',
          "Could not load today's work.",
        ),
        style: const TextStyle(color: DesktopTokens.meta, fontSize: 13.5),
      );
    }
    if (due.isEmpty) return _nothingDue(t, undated ?? 0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final task in due)
          _DayRow(task: task, arabic: Directionality.of(context) == TextDirection.rtl),
      ],
    );
  }

  /// The web's own sentence for a day with nothing on it. The count is the
  /// open work that carries no date, which is why it is not on this page.
  Widget _nothingDue(String Function(String, String) t, int undated) {
    final style = TextStyle(
      color: DesktopTokens.meta,
      fontSize: 13.5,
      height: 1.7,
    );
    return Text.rich(
      TextSpan(
        style: style,
        children: [
          TextSpan(
            text: t(
              'لا شيء مستحق عليك اليوم ولا شيء متأخر.',
              'Nothing is due on you today and nothing is late.',
            ),
          ),
          if (undated > 0)
            TextSpan(
              text: t(
                ' $undated من مهامك المفتوحة بلا تاريخ استحقاق، فلا تظهر هنا حتى يُحدد لها تاريخ.',
                undated == 1
                    ? ' 1 of your open tasks has no due date, so it does not appear here until it has one.'
                    : ' $undated of your open tasks have no due date, so they do not appear here until they have one.',
              ),
            ),
        ],
      ),
    );
  }
}

/// One task on today's page: what it is, and whether it is late or due today.
class _DayRow extends StatelessWidget {
  const _DayRow({required this.task, required this.arabic});

  final _DayTask task;
  final bool arabic;

  @override
  Widget build(BuildContext context) {
    String t(String ar, String en) => arabic ? ar : en;
    final now = DateTime.now();
    final due = task.dueDate;
    final when = due == null
        ? ''
        : task.isOverdue(now)
        ? t(
            'متأخر · ${hrLongDay(task.dueDate!.toIso8601String())}',
            'Late · ${_dayInEnglish(task.dueDate!)}',
          )
        : t('مستحق اليوم', 'Due today');
    return Padding(
      padding: const EdgeInsets.only(bottom: DesktopTokens.space12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              task.title,
              style: const TextStyle(
                color: DesktopTokens.ink,
                fontSize: 15,
                height: 1.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: DesktopTokens.space16),
          Text(
            when,
            style: TextStyle(
              color: task.isOverdue(now)
                  ? DesktopTokens.warning
                  : DesktopTokens.meta,
              fontSize: 12.5,
            ),
          ),
        ],
      ),
    );
  }
}

const _monthsEn = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

/// 12 December 2026, the English form of [hrLongDay]'s Arabic line.
String _dayInEnglish(DateTime date) =>
    '${date.day} ${_monthsEn[date.month - 1]} ${date.year}';

/// One row of `GET /internal/tasks`, only the fields this page reads.
class _DayTask {
  const _DayTask({
    required this.id,
    required this.title,
    required this.status,
    required this.performer,
    required this.dueDate,
  });

  static _DayTask? tryFromJson(Object? raw) {
    if (raw is! Map) return null;
    final id = raw['task_id'];
    if (id is! int) return null;
    final due = DateTime.tryParse('${raw['due_date'] ?? ''}');
    return _DayTask(
      id: id,
      title: '${raw['title'] ?? ''}',
      status: '${raw['status'] ?? ''}',
      performer: raw['performer_user_id'] is int
          ? raw['performer_user_id'] as int
          : null,
      dueDate: due?.toLocal(),
    );
  }

  final int id;
  final String title;
  final String status;
  final int? performer;
  final DateTime? dueDate;

  bool isMine(int userId) => performer == userId;

  /// The two states the web counts as finished, and the two it never lists.
  bool get isDone => status == 'Closed & Published' || status == 'Published';
  bool get isActive =>
      !isDone && status != 'Cancelled' && status != 'Draft';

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

  /// Today and anything late: the day's work, which is what this page is.
  bool isDue(DateTime now) => isDueToday(now) || isOverdue(now);

  static int byDueDate(_DayTask a, _DayTask b) {
    final left = a.dueDate;
    final right = b.dueDate;
    if (left == null && right == null) return a.id.compareTo(b.id);
    if (left == null) return 1;
    if (right == null) return -1;
    return left.compareTo(right);
  }
}
