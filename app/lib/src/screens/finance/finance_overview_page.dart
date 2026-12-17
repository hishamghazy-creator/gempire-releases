// Keep Material aligned with the application dependency.
// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:gempire_sync/gempire_sync.dart';

import '../../page_api.dart';
import 'finance_reader.dart';
import 'finance_widgets.dart';
import 'overview_grid.dart';

/// Finance hub only. Navigation and access checks are owned by the shell.
class FinanceOverviewPage extends StatefulWidget {
  const FinanceOverviewPage({
    super.key,
    required this.api,
    required this.onOpen,
    this.onUnauthorized,
  });
  final PageApi api;
  final ValueChanged<String> onOpen;
  final VoidCallback? onUnauthorized;

  @override
  State<FinanceOverviewPage> createState() => _FinanceOverviewPageState();
}

class _FinanceOverviewPageState extends State<FinanceOverviewPage> {
  final _reader = FinanceReader<List<ApiResult>>();
  int _revision = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant FinanceOverviewPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.api, widget.api)) _load();
  }

  Future<void> _load() async {
    final api = widget.api;
    final revision = ++_revision;
    await _reader.load(
      () => Future.wait([
        for (final endpoint in ['/invoices', '/payments', '/expenses'])
          api.get(endpoint, query: const {'page_size': '1'}),
        api.get('/financial-reports/hub-summary'),
      ]),
    );
    if (!mounted || revision != _revision) return;
    if (_reader.value?.any((r) => r.kind == ApiResultKind.unauthorized) ==
        true) {
      widget.onUnauthorized?.call();
    }
  }

  @override
  void dispose() {
    _reader.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _reader,
    builder: (context, _) {
      final result = _reader.value;
      if (result?.any(
            (r) =>
                r.kind == ApiResultKind.locked ||
                r.kind == ApiResultKind.unauthorized,
          ) ==
          true) {
        return const SizedBox.shrink();
      }
      // The summary is workspace-wide for permitted callers. Denying
      // view_finance denies this whole body; a null payroll field only makes
      // its own count unavailable (view_payroll is a separate permission).
      if (result?[3].status == 403) return const SizedBox.shrink();
      final rtl = Directionality.of(context) == TextDirection.rtl;
      String t(String ar, String en) => rtl ? ar : en;
      int? count(int index, [String key = 'total']) {
        final answer = result?[index];
        if (answer == null || !answer.ok) return null;
        final value = answer.map?[key];
        return value is int && value >= 0 ? value : null;
      }

      String amount(int? number, String ar, String en) => number == null
          ? t('العدد غير متاح', 'Count unavailable')
          : '$number ${t(ar, en)}';
      OverviewCard card(
        String title,
        String detail,
        String footer,
        String route,
      ) => OverviewCard(
        title: title,
        description: detail,
        footer: footer,
        onPressed: () => widget.onOpen(route),
      );
      return FinancePageBody(
        eyebrow: t('مركز القيادة', 'Command Center'),
        title: t('المالية', 'Finance'),
        description: t(
          'الفواتير والمدفوعات والمصروفات والرواتب والفترات والتقارير — في مكان واحد.',
          'Invoices, payments, expenses, payroll, periods and reports in one place.',
        ),
        children: [
          OverviewGrid(
            cards: [
              card(
                t('الفواتير', 'Invoices'),
                t(
                  'إعدادات الفوترة والبنود والانتقالات والتسويات.',
                  'Billing configurations, line items, transitions and adjustments.',
                ),
                amount(count(0), 'فواتير', 'invoices'),
                '/finance/invoices',
              ),
              card(
                t('المدفوعات', 'Payments'),
                t(
                  'المدفوعات المسجلة وتوزيعها مقابل الفواتير.',
                  'Recorded payments and their allocation against invoices.',
                ),
                amount(count(1), 'دفعات', 'payments'),
                '/finance/payments',
              ),
              card(
                t('المصروفات', 'Expenses'),
                t(
                  'طلبات المصروفات وقرارات الاعتماد.',
                  'Expense requests and approval decisions.',
                ),
                amount(count(2), 'مصروفات', 'expenses'),
                '/finance/expenses',
              ),
              card(
                t('الرواتب', 'Payroll'),
                t(
                  'هياكل الرواتب، فترات وسجلات الرواتب، المكافآت، الخصومات، السلف.',
                  'Salary structures, payroll periods and records, bonuses, deductions and advances.',
                ),
                amount(count(3, 'payroll_period_count'), 'فترات', 'periods'),
                '/finance/payroll',
              ),
              card(
                t('الفترات المالية', 'Financial Periods'),
                t(
                  'فتح/إغلاق الدورات الخاصة بالتقارير المالية.',
                  'Open or close financial reporting periods.',
                ),
                amount(count(3, 'financial_period_count'), 'فترات', 'periods'),
                '/finance/periods',
              ),
              card(
                t('التقارير المالية', 'Financial Reports'),
                t(
                  'الذمم المدينة وعروض التقارير المالية الأخرى.',
                  'Receivables and other financial reporting views.',
                ),
                t('عرض التقارير', 'View reports'),
                '/finance/reports',
              ),
            ],
          ),
        ],
      );
    },
  );
}
