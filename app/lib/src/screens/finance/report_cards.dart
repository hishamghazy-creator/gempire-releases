// Keep Material aligned with the application dependency.
// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:gempire_sync/gempire_sync.dart';

import '../../design/desktop_tokens.dart';
import '../../page_api.dart';
import 'finance_labels.dart';
import 'finance_reader.dart';
import 'finance_snapshot.dart';
import 'finance_widgets.dart';
import 'report_data.dart';

/// The three figures the web's Revenue report leads with: what was issued,
/// what was actually collected, and how many invoices the report counted.
class RevenueReportCard extends StatelessWidget {
  const RevenueReportCard({
    super.key,
    required this.data,
    required this.unavailable,
  });
  final RevenueReportData? data;
  final String unavailable;

  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    String t(String ar, String en) => rtl ? ar : en;
    final revenue = data;
    // The web's card headings carry the figure or the action, never a label:
    // on /finance/reports the big heading under «الإيرادات» is the issued
    // total itself. The three figures the report is made of follow it.
    return FinancePanel(
      eyebrow: t('الإيرادات', 'Revenue'),
      title: revenue == null ? unavailable : _figure(revenue.issued, rtl),
      child: revenue == null
          ? _Unavailable(text: unavailable)
          : LayoutBuilder(
              builder: (context, box) {
                final tiles = [
                  _Tile(
                    label: t('تم الإصدار', 'Issued'),
                    value: _figure(revenue.issued, rtl),
                    caption: t(
                      'كل اللي اتعملت بيه فاتورة',
                      'Everything invoiced',
                    ),
                  ),
                  _Tile(
                    label: t('المُحصَّل', 'Collected'),
                    value: _figure(revenue.collected, rtl),
                    caption: t(
                      'الفلوس اللي اتقبضت فعلاً',
                      'Money actually received',
                    ),
                  ),
                  _Tile(
                    label: t('الفواتير', 'Invoices'),
                    value: '${revenue.invoiceCount}',
                    caption: t(
                      'محسوبة في التقرير ده',
                      'Counted in this report',
                    ),
                  ),
                ];
                if (box.maxWidth < 560) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (var i = 0; i < tiles.length; i++) ...[
                        if (i > 0) const SizedBox(height: DesktopTokens.space12),
                        tiles[i],
                      ],
                    ],
                  );
                }
                // IntrinsicHeight gives the three tiles one height without
                // asking the page's unbounded column for one.
                return IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (var i = 0; i < tiles.length; i++) ...[
                        if (i > 0) const SizedBox(width: DesktopTokens.space12),
                        Expanded(child: tiles[i]),
                      ],
                    ],
                  ),
                );
              },
            ),
    );
  }
}

/// What was spent, by category, approved and still waiting.
class ExpensesReportCard extends StatelessWidget {
  const ExpensesReportCard({
    super.key,
    required this.data,
    required this.unavailable,
  });
  final ExpensesReportData? data;
  final String unavailable;

  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    String t(String ar, String en) => rtl ? ar : en;
    final theme = Theme.of(context);
    final report = data;
    return FinancePanel(
      eyebrow: t('المصروفات', 'Expenses'),
      title: t('تقرير المصروفات', 'Expenses report'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            t(
              'اللي اتصرف، بالفئة، المعتمد واللي لسه مستني.',
              'What was spent, by category, approved and still waiting.',
            ),
            style: theme.textTheme.bodyMedium?.copyWith(
              color: DesktopTokens.meta,
            ),
          ),
          const SizedBox(height: DesktopTokens.space20),
          if (report == null)
            _Unavailable(text: unavailable)
          else if (report.items.isEmpty)
            FinanceEmptyState(
              eyebrow: t('لسه مفيش', 'Nothing yet'),
              title: t('مفيش مصروفات مسجلة', 'No expenses recorded'),
              description: t(
                'أي مصروف معتمد أو مستني يظهر هنا بفئته.',
                'An approved or pending expense appears here by its category.',
              ),
            )
          else
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                columns: [
                  for (final label in [
                    t('الفئة', 'Category'),
                    t('المعتمد', 'Approved'),
                    t('قيد الانتظار', 'Pending'),
                  ])
                    DataColumn(label: Text(label)),
                ],
                rows: [
                  for (final row in report.items)
                    DataRow(
                      cells: [
                        DataCell(Text(row.category)),
                        DataCell(
                          Text(
                            aggregateMoney(
                              row.approved.displayTwoDecimals(),
                              arabic: rtl,
                            ),
                          ),
                        ),
                        DataCell(
                          Text(
                            aggregateMoney(
                              row.pending.displayTwoDecimals(),
                              arabic: rtl,
                            ),
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Revenue − Expenses − Adjustments for one project, asked for by its id.
///
/// `GET /financial-reports/project-financials/{id}` needs the narrower
/// `view_profitability` permission, so a person without it is answered 403
/// and the card says the figure is not available to them rather than drawing
/// a zero.
class ProjectFinancialsCard extends StatefulWidget {
  const ProjectFinancialsCard({
    super.key,
    required this.api,
    this.onUnauthorized,
  });
  final PageApi api;
  final VoidCallback? onUnauthorized;

  @override
  State<ProjectFinancialsCard> createState() => _ProjectFinancialsCardState();
}

class _ProjectFinancialsCardState extends State<ProjectFinancialsCard> {
  final _project = TextEditingController();
  final _reader = FinanceReader<(ApiResult, ProjectFinancialsData?)>();
  bool _invalid = false;

  @override
  void dispose() {
    _project.dispose();
    _reader.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final id = int.tryParse(_project.text.trim());
    if (id == null || id < 1) {
      setState(() => _invalid = true);
      return;
    }
    setState(() => _invalid = false);
    await _reader.load(() async {
      final result = await widget.api.get(
        '/financial-reports/project-financials/$id',
      );
      if (!result.ok) return (result, null);
      try {
        return (result, ProjectFinancialsData.fromJson(financeObject(result.json)));
      } on FormatException {
        return (result, null);
      }
    });
    if (mounted &&
        _reader.value?.$1.kind == ApiResultKind.unauthorized) {
      widget.onUnauthorized?.call();
    }
  }

  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    String t(String ar, String en) => rtl ? ar : en;
    final theme = Theme.of(context);
    return ListenableBuilder(
      listenable: _reader,
      builder: (context, _) {
        if (suppressFinanceBody(_reader.value?.$1)) {
          return const SizedBox.shrink();
        }
        final loading = _reader.status == FinanceReadStatus.loading;
        final answer = _reader.value?.$1;
        final report = _reader.value?.$2;
        final denied = answer != null && !answer.ok && answer.status == 403;
        return FinancePanel(
          eyebrow: t('الشؤون المالية للمشروع', 'Project financials'),
          title: t(
            'الإيراد − المصروف − التسويات',
            'Revenue − Expenses − Adjustments',
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              FinanceFormGrid(
                fields: [
                  FinanceField(
                    label: t('معرّف المشروع', 'Project ID'),
                    controller: _project,
                    number: true,
                  ),
                ],
              ),
              const SizedBox(height: DesktopTokens.space20),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: FinanceButton(
                  label: loading
                      ? t('جارٍ التحميل...', 'Loading...')
                      : t('تحميل', 'Load'),
                  onPressed: loading ? null : _load,
                ),
              ),
              if (_invalid)
                Padding(
                  padding: const EdgeInsets.only(top: DesktopTokens.space12),
                  child: Text(
                    t(
                      'اكتب معرّف مشروع صحيح.',
                      'Enter a valid project id.',
                    ),
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: DesktopTokens.danger,
                    ),
                  ),
                ),
              if (answer != null && !answer.ok && !denied)
                Padding(
                  padding: const EdgeInsets.only(top: DesktopTokens.space12),
                  child: Text(
                    t(
                      'تعذّر تحميل ماليات المشروع.',
                      'Could not load the project financials.',
                    ),
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: DesktopTokens.danger,
                    ),
                  ),
                ),
              if (denied)
                Padding(
                  padding: const EdgeInsets.only(top: DesktopTokens.space12),
                  child: Text(
                    t(
                      'ماليات المشروع مش مسموح لك بيها.',
                      'Project financials are not permitted for your account.',
                    ),
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: DesktopTokens.meta,
                    ),
                  ),
                ),
              if (report != null) ...[
                const SizedBox(height: DesktopTokens.space24),
                Wrap(
                  spacing: DesktopTokens.space24,
                  runSpacing: DesktopTokens.space16,
                  children: [
                    _Figure(
                      label: t('الإيراد', 'Revenue'),
                      value: aggregateMoney(
                        report.revenue.displayTwoDecimals(),
                        arabic: rtl,
                      ),
                    ),
                    _Figure(
                      label: t('المصروف', 'Expenses'),
                      value: aggregateMoney(
                        report.expenses.displayTwoDecimals(),
                        arabic: rtl,
                      ),
                    ),
                    _Figure(
                      label: t('التسويات', 'Adjustments'),
                      value: aggregateMoney(
                        report.adjustments.displayTwoDecimals(),
                        arabic: rtl,
                      ),
                    ),
                    _Figure(
                      label: t('النتيجة', 'Result'),
                      value: aggregateMoney(
                        report.result.displayTwoDecimals(),
                        arabic: rtl,
                      ),
                      strong: true,
                    ),
                  ],
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

/// An aggregate figure: the server's own currency when it sent one, the
/// company currency when it did not — the same split the web makes.
String _figure(ReportAmount amount, bool arabic) => amount.currency == null
    ? aggregateMoney(amount.amount.displayTwoDecimals(), arabic: arabic)
    : amount.display();

class _Tile extends StatelessWidget {
  const _Tile({
    required this.label,
    required this.value,
    required this.caption,
  });
  final String label, value, caption;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(DesktopTokens.space20),
      decoration: BoxDecoration(
        color: DesktopTokens.raised,
        borderRadius: BorderRadius.circular(DesktopTokens.radiusSmall),
        border: Border.all(color: DesktopTokens.hairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(label, style: theme.textTheme.labelSmall),
          const SizedBox(height: DesktopTokens.space8),
          Text(value, style: theme.textTheme.headlineSmall),
          const SizedBox(height: DesktopTokens.space8),
          Text(
            caption,
            style: theme.textTheme.bodySmall?.copyWith(
              color: DesktopTokens.meta,
            ),
          ),
        ],
      ),
    );
  }
}

class _Figure extends StatelessWidget {
  const _Figure({
    required this.label,
    required this.value,
    this.strong = false,
  });
  final String label, value;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: theme.textTheme.labelSmall),
        const SizedBox(height: DesktopTokens.space4),
        Text(
          value,
          style: strong
              ? theme.textTheme.headlineSmall
              : theme.textTheme.titleMedium,
        ),
      ],
    );
  }
}

class _Unavailable extends StatelessWidget {
  const _Unavailable({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: DesktopTokens.space16),
    child: Text(
      text,
      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
        color: DesktopTokens.meta,
      ),
    ),
  );
}
