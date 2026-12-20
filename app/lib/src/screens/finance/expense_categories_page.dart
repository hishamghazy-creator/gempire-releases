// ignore_for_file: deprecated_member_use

import '../offline/offline_notice.dart';
import 'package:flutter/material.dart';
import 'package:gempire_sync/gempire_sync.dart';

import '../../page_api.dart';
import 'finance_reader.dart';
import 'finance_snapshot.dart';
import 'finance_widgets.dart';

/// Blank while the amber strip is already saying there is no connection.
String offlineText(BuildContext context, String text) =>
    OfflineScope.isOffline(context) ? '' : text;

class ExpenseCategoriesPage extends StatefulWidget {
  const ExpenseCategoriesPage({
    super.key,
    required this.api,
    required this.onOpen,
    this.onUnauthorized,
  });
  final PageApi api;
  final ValueChanged<String> onOpen;
  final VoidCallback? onUnauthorized;

  @override
  State<ExpenseCategoriesPage> createState() => _ExpenseCategoriesPageState();
}

class _ExpenseCategoriesPageState extends State<ExpenseCategoriesPage> {
  final _reader = FinanceReader<(ApiResult, List<(String, String, bool)>?)>();
  int _revision = 0;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  @override
  void didUpdateWidget(covariant ExpenseCategoriesPage oldWidget) {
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
    await _reader.load(() async {
      final result = await widget.api.get('/expense-categories');
      return (
        result,
        result.ok
            ? [
                for (final row in financeRows(result.json))
                  (
                    financeValue<String>(row, 'category_code'),
                    financeValue<String>(row, 'category_name'),
                    financeValue<bool>(row, 'is_active'),
                  ),
              ]
            : null,
      );
    });
    if (mounted &&
        revision == _revision &&
        _reader.value?.$1.kind == ApiResultKind.unauthorized) {
      widget.onUnauthorized?.call();
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _reader,
    builder: (context, _) {
      if (suppressFinanceBody(_reader.value?.$1)) {
        return const SizedBox.shrink();
      }
      final rtl = Directionality.of(context) == TextDirection.rtl;
      String t(String ar, String en) => rtl ? ar : en;
      final loading = _reader.status == FinanceReadStatus.loading;
      final categories = _reader.value?.$2;
      return FinancePageBody(
        eyebrow: t('المالية', 'Finance'),
        title: t('فئات المصروفات', 'Expense Categories'),
        description: t(
          'كل فئة ينفع يتسجل تحتها مصروف.',
          'Each category can be used to record an expense.',
        ),
        refreshLabel: loading
            ? t('جارٍ التحديث...', 'Refreshing...')
            : t('تحديث', 'Refresh'),
        onRefresh: loading ? null : _refresh,
        headingAction: FinanceButton(
          label: t('المصروفات', 'Expenses'),
          onPressed: () => widget.onOpen('/finance/expenses'),
        ),
        children: [
          FinanceSurface(
            child: loading
                ? Center(child: Text(t('جارٍ التحميل...', 'Loading...')))
                : categories == null
                ? Center(
                    child: Text(
                      t(
                        offlineText(context, 'تعذّر تحميل فئات المصروفات.'),
                        'Could not load expense categories.',
                      ),
                    ),
                  )
                : categories.isEmpty
                ? FinanceEmptyState(
                    eyebrow: t('لسه مفيش', 'Nothing yet'),
                    title: t('مفيش فئات مصروفات', 'No expense categories'),
                    description: t(
                      'المسؤول التقني بيضيفها، ونموذج المصروف بيعرضها.',
                      'The technical administrator adds them and the expense form shows them.',
                    ),
                  )
                : SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: DataTable(
                      columns: [
                        DataColumn(
                          label: Text(t('رمز الفئة', 'Category Code')),
                        ),
                        DataColumn(label: Text(t('الفئة', 'Category'))),
                      ],
                      rows: [
                        for (final (code, name, _) in categories)
                          DataRow(
                            cells: [DataCell(Text(code)), DataCell(Text(name))],
                          ),
                      ],
                    ),
                  ),
          ),
        ],
      );
    },
  );
}
