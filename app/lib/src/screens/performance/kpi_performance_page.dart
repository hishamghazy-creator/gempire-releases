// Keep Material aligned with the application dependency.
// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:gempire_sync/gempire_sync.dart';

import '../../design/desktop_tokens.dart';
import '../../page_api.dart';
import '../finance/finance_reader.dart';
import '../finance/finance_widgets.dart';
import '../offline/offline_copy.dart';
import '../offline/offline_notice.dart';
import 'performance_data.dart';
import 'performance_kpi_empty_body.dart';

/// Body for `/performance` — the web's "KPI & Performance" screen.
///
/// The web draws three figures (completed and measurable, on-time rate, average
/// revisions), then a row per employee, and when nothing has been completed yet
/// it draws the stated empty state instead of zeros. This page does the same
/// from `GET /kpi/employees`, and falls back to the person's own row
/// (`GET /kpi/me`) for anyone the team view refuses.
class KpiPerformancePage extends StatefulWidget {
  const KpiPerformancePage({super.key, required this.api, this.onUnauthorized});

  final PageApi api;
  final VoidCallback? onUnauthorized;

  @override
  State<KpiPerformancePage> createState() => _KpiPerformancePageState();
}

class _KpiPerformancePageState extends State<KpiPerformancePage> {
  final _reader = FinanceReader<(ApiResult, List<TeamKpiPerson>?)>();

  @override
  void initState() {
    super.initState();
    _read();
  }

  @override
  void didUpdateWidget(covariant KpiPerformancePage oldWidget) {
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
        return FinancePageBody(
          eyebrow: t('مركز القيادة', 'Command Center'),
          title: t('مؤشرات الأداء', 'KPI & Performance'),
          description: _description(t),
          refreshLabel: t('تحديث', 'Refresh'),
          onRefresh: _read,
          children: [
            if (OfflineScope.isOffline(context))
              OfflineEmptyBody(arabic: arabic, kind: OfflineClass.notCarried)
            else
              Center(
                child: Text(
                  t(
                    'تعذّر تحميل بيانات الأداء.',
                    'Could not load the performance data.',
                  ),
                ),
              ),
          ],
        );
      }
      // Nothing completed in the period: the web draws its stated empty state
      // rather than a row of zeros, and so does this.
      if (_completed(people) == 0) {
        return PerformanceKpiEmptyBody(onRefresh: _read);
      }

      final completed = _completed(people);
      final onTime = people.fold<int>(0, (sum, p) => sum + _int(p, 'on_time'));
      final revisions = people.fold<int>(
        0,
        (sum, p) => sum + _int(p, 'revisions'),
      );
      final onTimeRate = completed == 0 ? null : (100 * onTime / completed);
      final averageRevisions = completed == 0 ? null : revisions / completed;

      return FinancePageBody(
        eyebrow: t('مركز القيادة', 'Command Center'),
        title: t('مؤشرات الأداء', 'KPI & Performance'),
        description: _description(t),
        refreshLabel: t('تحديث', 'Refresh'),
        onRefresh: _read,
        descriptionLines: 2,
        children: [
          LayoutBuilder(
            builder: (context, box) {
              final width = box.maxWidth;
              final columns = width >= 720 ? 3 : 1;
              return GridView.count(
                crossAxisCount: columns,
                shrinkWrap: true,
                primary: false,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 16,
                crossAxisSpacing: 16,
                childAspectRatio: columns == 3 ? 2.1 : 3.4,
                children: [
                  _figure(
                    context,
                    t('مكتملة، قابلة للقياس', 'Completed, measurable'),
                    '$completed',
                  ),
                  _figure(
                    context,
                    t('معدل الالتزام بالوقت', 'On-time rate'),
                    _percent(onTimeRate),
                  ),
                  _figure(
                    context,
                    t('متوسط المراجعات', 'Avg. revisions'),
                    _decimal(averageRevisions),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 24),
          FinancePanel(
            eyebrow: t('الأداء', 'Performance'),
            title: t('حسب الموظف', 'By employee'),
            // The tile above already carries the completed total; this says
            // how many people it is spread over, so the same number never
            // appears twice and invites someone to add the column up.
            trailing: FinanceCountChip(
              arabic
                  ? '${people.length} موظف'
                  : '${people.length} ${people.length == 1 ? 'person' : 'people'}',
            ),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                columns: [
                  for (final name in [
                    t('الموظف', 'Employee'),
                    t('مكتملة', 'Completed'),
                    t('في الوقت المحدد', 'On-time'),
                    t('متوسط المراجعات', 'Avg. revisions'),
                    t('مفتوح الآن', 'Open now'),
                  ])
                    DataColumn(label: Text(name)),
                ],
                rows: [
                  for (final person in people)
                    DataRow(
                      cells: [
                        DataCell(Text(person.name)),
                        DataCell(Text('${_int(person, 'approved')}')),
                        DataCell(Text('${_int(person, 'on_time')}')),
                        DataCell(
                          Text(
                            _decimal(
                              _int(person, 'approved') == 0
                                  ? null
                                  : _int(person, 'revisions') /
                                        _int(person, 'approved'),
                            ),
                          ),
                        ),
                        DataCell(Text('${_int(person, 'active')}')),
                      ],
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          Text(
            t(
              'اللي لسه مش مقاس: المهام المتوقفة حاليًا لكل موظف، لأن الخادم مبيبعتش العدد ده في صف المؤشرات.',
              'Not measured here yet: how many tasks each person is blocked on — the KPI row the server sends does not carry that figure.',
            ),
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      );
    },
  );

  Widget _figure(BuildContext context, String label, String value) => Container(
    padding: const EdgeInsets.all(DesktopTokens.space24),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(DesktopTokens.radiusCard),
      border: Border.all(color: DesktopTokens.topEdge),
      gradient: const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [DesktopTokens.raised, DesktopTokens.column],
        stops: [0, .55],
      ),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          label,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          value,
          style: Theme.of(
            context,
          ).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w800),
        ),
      ],
    ),
  );

  String _description(String Function(String, String) t) => t(
    'التسليم في الوقت المحدد والمساهمة التشغيلية، مُقاسة من بيانات إنجاز فعلية — وليست استبيانًا ولا تخمينًا.',
    'On-time delivery and operational contribution, measured from real completion data -- not a survey, not a guess.',
  );

  int _int(TeamKpiPerson person, String key) => person.flat[key]?.toInt() ?? 0;

  int _completed(List<TeamKpiPerson> people) =>
      people.fold<int>(0, (sum, person) => sum + _int(person, 'approved'));

  String _percent(double? value) =>
      value == null ? '-' : '${value.toStringAsFixed(1)} %';

  String _decimal(double? value) =>
      value == null ? '-' : value.toStringAsFixed(1);
}
