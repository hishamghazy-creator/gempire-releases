// Keep Material aligned with the application dependency.
// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:gempire_sync/gempire_sync.dart';

import '../../page_api.dart';
import '../finance/finance_reader.dart';
import '../offline/offline_copy.dart';
import '../offline/offline_notice.dart';
import 'performance_data.dart';
import 'kpi_setup.dart';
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

  /// The configured KPI list, `GET /kpi/metrics`. Only management reads it:
  /// everyone else is answered with the enabled rows alone, and only
  /// management may add one or hide one.
  final _metrics = FinanceReader<(ApiResult, List<KpiMetric>?)>();
  int? _busyId;
  bool _adding = false, _invalid = false;

  /// True only when the team read itself succeeded. The person's own row is
  /// also a success, but it says nothing about being allowed to change the
  /// list, so it never turns the setup block on.
  bool _canManage = false;
  ApiResult? _writeFailure;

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
    _metrics.dispose();
    super.dispose();
  }

  Future<void> _read() async {
    final api = widget.api;
    _canManage = false;
    await _reader.load(() async {
      final team = await api.get('/kpi/employees');
      if (team.ok) {
        _canManage = true;
        return (team, _people(team.json));
      }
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
    // The team read is management-only, so its success is what says this
    // person may change the KPI list at all. A refused read leaves the setup
    // block out entirely rather than drawing buttons that answer 403.
    if (mounted && identical(api, widget.api) && _canManage) {
      await _loadMetrics();
    }
  }

  Future<void> _loadMetrics() async {
    final api = widget.api;
    await _metrics.load(() async {
      final result = await api.get('/kpi/metrics');
      if (!result.ok) return (result, null);
      final rows = bareRows(result.json);
      if (rows == null) return (result, null);
      return (result, [for (final row in rows) KpiMetric.fromJson(row)]);
    });
  }

  /// Hides or shows one KPI. The row stays in the server's table either way, so
  /// a hidden KPI can come back without being retyped.
  ///
  /// PATCH: this write waits on the shared transport accepting more than GET
  /// and POST. The call is written as the web makes it; until that transport
  /// patch lands it answers as a failed send, which the block reports.
  Future<void> _toggle(KpiMetric metric, bool enabled) async {
    if (_busyId != null) return;
    setState(() {
      _busyId = metric.id;
      _writeFailure = null;
    });
    final result = await widget.api.patch(
      '/kpi/metrics/${metric.id}',
      body: {'enabled': enabled},
    );
    if (!mounted) return;
    if (result.kind == ApiResultKind.unauthorized) {
      widget.onUnauthorized?.call();
      return;
    }
    setState(() {
      _busyId = null;
      _writeFailure = result.ok ? null : result;
    });
    if (result.ok) await _loadMetrics();
  }

  /// Adds a manual KPI: the name the person typed, an optional unit, and the
  /// code the server requires derived from the name.
  Future<void> _add(String label, String? unit) async {
    if (label.isEmpty) {
      setState(() {
        _invalid = true;
        _writeFailure = null;
      });
      return;
    }
    final known = _metrics.value?.$2 ?? const <KpiMetric>[];
    var last = 0;
    for (final metric in known) {
      if (metric.sortOrder > last) last = metric.sortOrder;
    }
    setState(() {
      _adding = true;
      _invalid = false;
      _writeFailure = null;
    });
    final result = await widget.api.post(
      '/kpi/metrics',
      body: {
        'code': kpiCodeFor(
          label,
          seed: DateTime.now().millisecondsSinceEpoch,
        ),
        'label': label,
        'kind': 'manual',
        if (unit != null) 'unit': unit,
        'sort_order': last + 1,
      },
    );
    if (!mounted) return;
    if (result.kind == ApiResultKind.unauthorized) {
      widget.onUnauthorized?.call();
      return;
    }
    setState(() {
      _adding = false;
      _writeFailure = result.ok ? null : result;
    });
    if (result.ok) await _loadMetrics();
  }

  /// The setup block, or null for someone who may not change the list.
  Widget? _setupBlock() {
    final metrics = _metrics.value?.$2;
    if (metrics == null) return null;
    return KpiSetupBlock(
      metrics: metrics,
      busyId: _busyId,
      adding: _adding,
      invalid: _invalid,
      failed: _writeFailure != null,
      onToggle: (metric, enabled) => _toggle(metric, enabled),
      onAdd: (label, unit) => _add(label, unit),
    );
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
          after: _setupBlock(),
          message: OfflineScope.isOffline(context)
              // Performance figures are not a carried type: nothing was
              // asked, so nothing failed, and nothing is coming by sync.
              ? OfflineCopy.notOnThisMachine(arabic)
              : t(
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
        after: _setupBlock(),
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
          'المُكلَّف',
          'معتمد',
          // في الوقت المحدد: the deployed bundle pairs the key 'On time' with
          // this. The audit's table gives في الميعاد, which the bundle does not
          // put beside that key.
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

  /// Arabic counts keep the numeral in the singular too, as the web prints
  /// them: "1 مهمة واحدة" and "1 مرة واحدة", then "0 مهام" and "N مهام".
  String _tasks(int? count, {required bool arabic, bool reviews = false}) {
    if (count == null) return '-';
    if (!arabic) {
      final noun = reviews
          ? (count == 1 ? 'review' : 'reviews')
          : (count == 1 ? 'task' : 'tasks');
      return '$count $noun';
    }
    if (count == 1) return reviews ? '1 مرة واحدة' : '1 مهمة واحدة';
    return reviews ? '$count مرات' : '$count مهام';
  }
}
