// Keep Material aligned with the application dependency.
// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:gempire_sync/gempire_sync.dart';

import '../../page_api.dart';
import '../finance/finance_reader.dart';
import 'performance_data.dart';
import 'performance_kpi_empty_body.dart';
import 'team_kpi_body.dart';

/// Body for `/kpi` — the web's Team KPIs screen.
///
/// A manager or owner reads everyone (`GET /kpi/employees`). Anyone else is
/// refused by the server, and the page then asks for their own row
/// (`GET /kpi/me`) — which is what the web does too.
///
/// The columns are the configured KPI list the server sends on each row, so a
/// KPI added later shows here without a new build; the eleven flat figures are
/// the fallback when the list is absent.
class TeamKpisPage extends StatefulWidget {
  const TeamKpisPage({super.key, required this.api, this.onUnauthorized});

  final PageApi api;
  final VoidCallback? onUnauthorized;

  @override
  State<TeamKpisPage> createState() => _TeamKpisPageState();
}

class _TeamKpisPageState extends State<TeamKpisPage> {
  final _reader = FinanceReader<(ApiResult, List<TeamKpiPerson>?)>();

  @override
  void initState() {
    super.initState();
    _read();
  }

  @override
  void didUpdateWidget(covariant TeamKpisPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.api, widget.api)) _read();
  }

  @override
  void dispose() {
    _reader.dispose();
    super.dispose();
  }

  Future<void> _read() async {
    final api = widget.api;
    await _reader.load(() async {
      final team = await api.get('/kpi/employees');
      if (team.ok) return (team, _people(team.json));
      // Not management: the server refuses the team view and the person's own
      // row is the one the web shows them instead.
      if (team.status == 403 || team.kind == ApiResultKind.notFound) {
        final mine = await api.get('/kpi/me');
        if (!mine.ok) return (mine, null);
        final row = mine.json;
        return (mine, row is Map<String, Object?> ? _people([row]) : null);
      }
      return (team, null);
    });
    if (mounted &&
        identical(api, widget.api) &&
        _reader.value?.$1.kind == ApiResultKind.unauthorized) {
      widget.onUnauthorized?.call();
    }
  }

  List<TeamKpiPerson>? _people(Object? json) {
    final rows = bareRows(json);
    if (rows == null) return null;
    return [for (final row in rows) TeamKpiPerson.fromJson(row)];
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _reader,
    builder: (context, _) {
      final arabic = Directionality.of(context) == TextDirection.rtl;
      String t(String ar, String en) => arabic ? ar : en;
      final answer = _reader.value?.$1;
      final people = _reader.value?.$2;
      final loading = _reader.status == FinanceReadStatus.loading;
      if (answer?.kind == ApiResultKind.locked ||
          answer?.kind == ApiResultKind.unauthorized) {
        return const SizedBox.shrink();
      }

      if (loading) {
        return Center(
          child: Text(
            t('جارٍ تحميل بيانات الأداء...', 'Loading performance data...'),
          ),
        );
      }
      if (people == null) {
        return TeamKpiBody(
          columns: _flatColumns(arabic),
          rows: const [],
          onRefresh: _read,
          message: t(
            'تعذّر تحميل بيانات الأداء.',
            'Could not load the performance data.',
          ),
        );
      }
      if (people.isEmpty) {
        return PerformanceKpiEmptyBody(onRefresh: _read);
      }
      final metrics = people.first.metrics;
      final columns = <String>[
        t('الاسم', 'Name'),
        t('القسم', 'Department'),
        if (metrics.isEmpty)
          ..._flatColumns(arabic).skip(2)
        else
          for (final metric in metrics) metric.label,
      ];
      return TeamKpiBody(
        columns: columns,
        rows: [
          for (final person in people)
            [
              person.name,
              person.department ?? '-',
              if (metrics.isEmpty)
                ..._flatCells(person, arabic)
              else
                for (final metric in person.metrics)
                  _value(metric.value, metric.unit, arabic),
            ],
        ],
        onRefresh: _read,
      );
    },
  );

  /// The eleven columns the server has always sent, used only when the
  /// configured KPI list is missing from the response.
  List<String> _flatColumns(bool arabic) => arabic
      ? const [
          'الاسم',
          'القسم',
          'المسند',
          'معتمد',
          'في الوقت المحدد',
          'متأخر ومفتوح',
          'المراجعات',
          'متوسط الجودة',
          'معدل الالتزام بالوقت',
          'متوسط التأخير',
          'المهام النشطة',
        ]
      : const [
          'Name',
          'Department',
          'Assigned',
          'Approved',
          'On time',
          'Overdue and open',
          'Reviews',
          'Average quality',
          'On-time rate',
          'Average delay',
          'Active tasks',
        ];

  List<String> _flatCells(TeamKpiPerson person, bool arabic) {
    final flat = person.flat;
    String count(String key, {bool reviews = false}) =>
        _tasks(flat[key]?.toInt(), arabic: arabic, reviews: reviews);
    return [
      count('assigned'),
      count('approved'),
      count('on_time'),
      count('late_open'),
      count('revisions', reviews: true),
      _value(flat['avg_score']?.toDouble(), null, arabic),
      _value(flat['on_time_pct']?.toDouble(), '%', arabic),
      _value(flat['avg_delay_days']?.toDouble(), arabic ? 'يوم' : 'd', arabic),
      count('active'),
    ];
  }

  /// A number as the web prints it: whole numbers stay whole, one decimal
  /// otherwise, the unit after it, and a dash when the server sent nothing.
  String _value(double? value, String? unit, bool arabic) {
    if (value == null) return '-';
    final text = value == value.roundToDouble()
        ? value.toStringAsFixed(0)
        : value.toStringAsFixed(1);
    if (unit == null || unit.isEmpty) return text;
    return unit == '%' ? '$text %' : '$text $unit';
  }

  /// Arabic counts read "مهمة واحدة" for one and "مهام" from two up.
  String _tasks(int? count, {required bool arabic, bool reviews = false}) {
    if (count == null) return '-';
    if (!arabic) {
      final noun = reviews
          ? (count == 1 ? 'review' : 'reviews')
          : (count == 1 ? 'task' : 'tasks');
      return '$count $noun';
    }
    if (count == 1) return reviews ? 'مرة واحدة' : 'مهمة واحدة';
    return reviews ? '$count مرات' : '$count مهام';
  }
}
