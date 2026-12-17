// Keep Material aligned with the application dependency.
// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import '../../design/desktop_tokens.dart';
import '../finance/finance_widgets.dart';

/// Display cells in exactly the order of the owner web table. The adapter
/// supplies each display value from its server field. A missing field remains
/// null; there is no client-side KPI or ratio calculation here.
class TeamKpiRow {
  const TeamKpiRow({
    required this.name,
    required this.department,
    this.assigned,
    this.approved,
    this.onTime,
    this.overdueAndOpen,
    this.reviews,
    this.averageQuality,
    this.onTimeRate,
    this.averageDelay,
    this.activeTasks,
  });
  final String name;
  final String department;
  final String? assigned;
  final String? approved;
  final String? onTime;
  final String? overdueAndOpen;
  final String? reviews;
  final String? averageQuality;
  final String? onTimeRate;
  final String? averageDelay;
  final String? activeTasks;

  List<String?> get cells => [
    name,
    department,
    assigned,
    approved,
    onTime,
    overdueAndOpen,
    reviews,
    averageQuality,
    onTimeRate,
    averageDelay,
    activeTasks,
  ];
}

class TeamKpiBody extends StatelessWidget {
  const TeamKpiBody({
    super.key,
    required this.rows,
    this.onRefresh,
    this.loading = false,
  });
  final List<TeamKpiRow> rows;
  final VoidCallback? onRefresh;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final theme = Theme.of(context);
    String t(String ar, String en) => rtl ? ar : en;
    final headings = [
      t('الاسم', 'Name'),
      t('القسم', 'Department'),
      t('المسند', 'Assigned'),
      t('معتمد', 'Approved'),
      t('في الوقت المحدد', 'On time'),
      t('متأخر ومفتوح', 'Overdue and open'),
      t('المراجعات', 'Reviews'),
      t('متوسط الجودة', 'Average quality'),
      t('معدل الالتزام بالوقت', 'On-time rate'),
      t('متوسط التأخير', 'Average delay'),
      t('المهام النشطة', 'Active tasks'),
    ];
    const widths = [1.12, 1.24, .88, .85, .91, .91, .95, .93, 1.18, .88, .90];
    return FinancePageBody(
      eyebrow: t('الأداء', 'Performance'),
      title: t('مؤشرات الفريق', 'Team KPIs'),
      description: t(
        'آخر 30 يوم. المدير بيشوف الكل ويقدر يضيف مؤشرات جديدة، وكل واحد بيشوف أرقامه.',
        'Last 30 days. Managers see everyone and can add KPIs; each person sees their own figures.',
      ),
      refreshLabel: loading
          ? t('جارٍ التحديث...', 'Refreshing...')
          : t('تحديث', 'Refresh'),
      onRefresh: loading ? null : onRefresh,
      children: [
        LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SizedBox(
              width: constraints.maxWidth < 875 ? 875 : constraints.maxWidth,
              child: Table(
                defaultVerticalAlignment: TableCellVerticalAlignment.middle,
                columnWidths: {
                  for (var i = 0; i < widths.length; i++)
                    i: FlexColumnWidth(widths[i]),
                },
                children: [
                  TableRow(
                    children: [
                      for (var i = 0; i < headings.length; i++)
                        Padding(
                          key: ValueKey('team-kpi-header-$i'),
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: Text(
                            headings[i],
                            textAlign: TextAlign.center,
                            style: theme.textTheme.titleMedium,
                          ),
                        ),
                    ],
                  ),
                  for (var row = 0; row < rows.length; row++)
                    TableRow(
                      children: [
                        for (var cell = 0; cell < headings.length; cell++)
                          Padding(
                            key: ValueKey('team-kpi-cell-$row-$cell'),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            child: Text(
                              rows[row].cells[cell] ?? '-',
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: DesktopTokens.ink,
                                height: 1.5,
                              ),
                            ),
                          ),
                      ],
                    ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
