// ignore_for_file: deprecated_member_use

import '../offline/offline_notice.dart';
import 'package:flutter/material.dart';
import 'package:gempire_sync/gempire_sync.dart';

import '../../page_api.dart';
import 'finance_reader.dart';
import 'finance_snapshot.dart';
import 'finance_widgets.dart';
import 'report_cards.dart';
import 'report_data.dart';
import 'finance_labels.dart';

/// Blank while the amber strip is already saying there is no connection.
String offlineText(BuildContext context, String text) =>
    OfflineScope.isOffline(context) ? '' : text;

class FinancialReportsPage extends StatefulWidget {
  const FinancialReportsPage({
    super.key,
    required this.api,
    this.onUnauthorized,
  });
  final PageApi api;
  final VoidCallback? onUnauthorized;

  @override
  State<FinancialReportsPage> createState() => _FinancialReportsPageState();
}

class _FinancialReportsPageState extends State<FinancialReportsPage> {
  final _reader = FinanceReader<List<ApiResult>>();
  int _revision = 0;
  String t(String ar, String en) =>
      Directionality.of(context) == TextDirection.rtl ? ar : en;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  @override
  void didUpdateWidget(covariant FinancialReportsPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.api, widget.api)) _refresh();
  }

  @override
  void dispose() {
    _reader.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    final revision = ++_revision;
    final api = widget.api;
    await _reader.load(
      () => Future.wait([
        for (final part in ['revenue', 'receivables', 'aging', 'expenses'])
          api.get('/financial-reports/$part'),
      ]),
    );
    if (mounted &&
        revision == _revision &&
        _reader.value?.any(
              (result) => result.kind == ApiResultKind.unauthorized,
            ) ==
            true) {
      widget.onUnauthorized?.call();
    }
  }

  T? _decode<T>(int index, T Function(Map<String, Object?>) read) {
    final result = _reader.value?[index];
    if (result == null || !result.ok) return null;
    try {
      return read(financeObject(result.json));
    } on FormatException {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _reader,
    builder: (context, _) {
      if (_reader.value?.any(suppressFinanceBody) == true) {
        return const SizedBox.shrink();
      }
      final loading = _reader.status == FinanceReadStatus.loading;
      final arabic = Directionality.of(context) == TextDirection.rtl;
      final revenue = _decode(0, RevenueReportData.fromJson);
      final receivables = _decode(1, ReceivablesReportData.fromJson);
      final aging = _decode(2, AgingReportData.fromJson);
      final expenses = _decode(3, ExpensesReportData.fromJson);
      final unavailable = t(
        offlineText(context, 'تعذّر تحميل البيانات.'),
        'Could not load this data.',
      );
      return FinancePageBody(
        eyebrow: t('الدفعة 12', 'Batch 12'),
        title: t('التقارير المالية', 'Financial Reports'),
        description: t(
          'كل رقم هنا يُحتسب مباشرةً من سجلات الفواتير/المدفوعات/المصروفات — وليس رقمًا مخزّنًا مؤقتًا أبدًا.',
          'Every figure comes directly from invoice, payment and expense records, never a cached number.',
        ),
        refreshLabel: loading
            ? t('جارٍ التحديث...', 'Refreshing...')
            : t('تحديث', 'Refresh'),
        onRefresh: loading ? null : _refresh,
        children: [
          if (loading)
            Center(
              child: Text(t('جارٍ تحميل التقارير...', 'Loading reports...')),
            )
          else ...[
            // The web's Revenue report leads with three figures side by
            // side; the desktop prints the same three, not a sentence that
            // folds two of them into the third.
            RevenueReportCard(data: revenue, unavailable: unavailable),
            FinancePanel(
              eyebrow: t('الذمم المدينة', 'Receivables'),
              title: receivables == null
                  ? unavailable
                  : t(
                      '${_aggregate(receivables.outstanding, true)} مستحقة',
                      '${_aggregate(receivables.outstanding, false)} outstanding',
                    ),
              headingGap: 29,
              child: receivables == null
                  ? _muted(null)
                  : receivables.items.isEmpty
                  ? _muted(
                      receivables.outstanding.amount.isZero
                          ? t(
                              'لا توجد ذمم مدينة مستحقة.',
                              'No outstanding receivables.',
                            )
                          : t(
                              'لم يرجع الخادم تفاصيل الذمم.',
                              'The server did not return receivable rows.',
                            ),
                    )
                  : _table(
                      [
                        t('الفاتورة', 'Invoice'),
                        t('الاستحقاق', 'Due'),
                        t('المستحق', 'Outstanding'),
                        t('الحالة', 'Status'),
                      ],
                      [
                        for (final item in receivables.items)
                          [
                            item.number ?? '#${item.id}',
                            item.due ?? '-',
                            _aggregate(item.outstanding, arabic),
                            invoiceStatusLabel(item.status, t),
                          ],
                      ],
                    ),
            ),
            FinancePanel(
              eyebrow: t('الفئات', 'Aging'),
              title: t('تقادم الذمم المدينة', 'Receivable Aging'),
              headingGap: 29,
              child: aging == null
                  ? _muted(unavailable)
                  : _table(
                      [
                        t('الفئة', 'Bucket'),
                        t('المستحق', 'Outstanding'),
                        t('الفواتير', 'Invoices'),
                      ],
                      [
                        for (final bucket in aging.buckets)
                          [
                            agingBucketLabel(bucket.name, t),
                            _aggregate(bucket.outstanding, arabic),
                            '${bucket.invoiceCount}',
                          ],
                      ],
                    ),
            ),
            ExpensesReportCard(data: expenses, unavailable: unavailable),
            ProjectFinancialsCard(
              api: widget.api,
              onUnauthorized: widget.onUnauthorized,
            ),
          ],
        ],
      );
    },
  );

  /// A receivables or aging figure: the server's currency when the row
  /// carried one, the company currency when it did not.
  String _aggregate(ReportAmount amount, bool arabic) =>
      amount.currency == null
      ? aggregateMoney(amount.amount.displayTwoDecimals(), arabic: arabic)
      : amount.display();

  Widget _muted(String? value) => SizedBox(
    height: 40,
    child: value == null
        ? null
        : Align(
            alignment: AlignmentDirectional.topStart,
            child: Text(
              value,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
  );

  Widget _table(List<String> labels, List<List<String>> cells) =>
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          columns: [for (final label in labels) DataColumn(label: Text(label))],
          rows: [
            for (final row in cells)
              DataRow(cells: [for (final value in row) DataCell(Text(value))]),
          ],
        ),
      );
}
