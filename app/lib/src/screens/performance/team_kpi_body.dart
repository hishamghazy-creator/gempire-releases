// Keep Material aligned with the application dependency.
// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import '../../design/desktop_tokens.dart';
import '../finance/finance_widgets.dart';

/// The team table the web draws on /kpi.
///
/// The columns are supplied, not fixed here: the web builds them from the
/// configured KPI list the server sends on every row, so a KPI added later
/// appears without a new build. A caller with no configured list falls back to
/// the eleven flat figures the server has always sent.
class TeamKpiBody extends StatelessWidget {
  const TeamKpiBody({
    super.key,
    required this.columns,
    required this.rows,
    this.onRefresh,
    this.loading = false,
    this.message,
    this.after,
  });
  final List<String> columns;
  final List<List<String?>> rows;
  final VoidCallback? onRefresh;
  final bool loading;

  /// Drawn in place of the table when the read failed. Null means the table
  /// itself is the answer.
  final String? message;

  /// Drawn under the table: the KPI setup block, which only management sees.
  /// Null leaves the page exactly as the table alone.
  final Widget? after;

  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final theme = Theme.of(context);
    String t(String ar, String en) => rtl ? ar : en;
    return FinancePageBody(
      eyebrow: t('الأداء', 'Performance'),
      // مؤشرات الفريق, not مؤشرات أداء الفريق: the deployed bundle pairs the key
      // 'Team KPIs' with this string. The audit's table gives the longer one.
      title: t('مؤشرات الفريق', 'Team KPIs'),
      description: t(
        // The server answers with the month to date: the page sends no from/to,
        // so a 30-day window was a promise the data did not keep. The sentence
        // says what the figures actually cover.
        'الشهر الحالي حتى الآن. المدير بيشوف الكل وبيقدر يضيف مؤشرات جديدة، وكل واحد بيشوف أرقامه.',
        'The month so far. Managers see everyone and can add their own KPIs; everyone else sees their own numbers.',
      ),
      refreshLabel: loading
          ? t('جارٍ التحديث...', 'Refreshing...')
          : t('تحديث', 'Refresh'),
      onRefresh: loading ? null : onRefresh,
      descriptionLines: 1,
      children: [
        if (message != null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: Text(
              message!,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: DesktopTokens.meta,
              ),
            ),
          )
        else
          // The web draws this table flat on the page, not inside a card.
          LayoutBuilder(
              builder: (context, constraints) => SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: SizedBox(
                  width: constraints.maxWidth < 900
                      ? 900
                      : constraints.maxWidth,
                  child: Table(
                    defaultVerticalAlignment: TableCellVerticalAlignment.middle,
                    columnWidths: {
                      for (var i = 0; i < columns.length; i++)
                        i: FlexColumnWidth(i < 2 ? 1.25 : 1.0),
                    },
                    children: [
                      TableRow(
                        children: [
                          for (var i = 0; i < columns.length; i++)
                            Padding(
                              key: ValueKey('team-kpi-header-$i'),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 4,
                                vertical: 8,
                              ),
                              child: Text(
                                columns[i],
                                textAlign: TextAlign.center,
                                style: theme.textTheme.titleMedium,
                              ),
                            ),
                        ],
                      ),
                      for (var row = 0; row < rows.length; row++)
                        TableRow(
                          children: [
                            for (var cell = 0; cell < columns.length; cell++)
                              Padding(
                                key: ValueKey('team-kpi-cell-$row-$cell'),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                // Every cell is the same height, so a
                                // department that needs two lines never makes
                                // its row taller than the others.
                                child: SizedBox(
                                  height: 40,
                                  child: Align(
                                    alignment: Alignment.center,
                                    child: Tooltip(
                                      message: _cell(row, cell),
                                      waitDuration: const Duration(
                                        milliseconds: 400,
                                      ),
                                      child: Text(
                                        _cell(row, cell),
                                        // The department may take two lines
                                        // and keeps its whole word; every
                                        // other cell stays on one.
                                        maxLines: cell == 1 ? 2 : 1,
                                        overflow: TextOverflow.ellipsis,
                                        textAlign: TextAlign.center,
                                        style: theme.textTheme.bodyMedium
                                            ?.copyWith(
                                              color: DesktopTokens.ink,
                                              height: 1.35,
                                            ),
                                      ),
                                    ),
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
        if (after != null) ...[
          const SizedBox(height: DesktopTokens.space32),
          after!,
        ],
      ],
    );
  }

  String _cell(int row, int column) {
    final values = rows[row];
    return column < values.length ? (values[column] ?? '-') : '-';
  }
}
