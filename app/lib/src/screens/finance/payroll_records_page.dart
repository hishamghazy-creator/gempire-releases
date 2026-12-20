// ignore_for_file: deprecated_member_use

import '../offline/offline_notice.dart';
import 'package:flutter/material.dart';
import 'package:gempire_sync/gempire_sync.dart';

import '../../page_api.dart';
import 'finance_dropdown.dart';
import 'finance_reader.dart';
import 'finance_snapshot.dart';
import 'finance_widgets.dart';
import 'periods_page.dart';
import 'payroll_record_data.dart';
import 'server_amount.dart';

/// Blank while the amber strip is already saying there is no connection.
String offlineText(BuildContext context, String text) =>
    OfflineScope.isOffline(context) ? '' : text;

class PayrollRecordsPage extends StatelessWidget {
  const PayrollRecordsPage({super.key, required this.api, this.onUnauthorized});
  final PageApi api;
  final VoidCallback? onUnauthorized;

  @override
  Widget build(BuildContext context) => _PayrollRecordsPage(
    key: ObjectKey(api),
    api: api,
    onUnauthorized: onUnauthorized,
  );
}

class _PayrollRecordsPage extends StatefulWidget {
  const _PayrollRecordsPage({
    super.key,
    required this.api,
    this.onUnauthorized,
  });
  final PageApi api;
  final VoidCallback? onUnauthorized;

  @override
  State<_PayrollRecordsPage> createState() => _PayrollRecordsPageState();
}

class _PayrollRecordsPageState extends State<_PayrollRecordsPage> {
  final _periods = FinanceReader<(ApiResult, List<PayrollPeriodRow>?)>();
  final _records = FinanceReader<(ApiResult, List<PayrollRecordData>?)>();
  int _revision = 0, _recordRevision = 0;
  int? _selected;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  @override
  void dispose() {
    _periods.dispose();
    _records.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    final revision = ++_revision;
    ++_recordRevision;
    _records.clear();
    await _periods.load(() async {
      final result = await widget.api.get('/payroll-periods');
      return (
        result,
        result.ok
            ? [
                for (final row in financeRows(result.json))
                  PayrollPeriodRow.fromJson(row, payroll: true),
              ]
            : null,
      );
    });
    if (!mounted || revision != _revision) return;
    if (_periods.value?.$1.kind == ApiResultKind.unauthorized) {
      widget.onUnauthorized?.call();
      return;
    }
    if (_selected case final id?) {
      if (_periods.value?.$2?.any((row) => row.id == id) == true) {
        await _loadRecords(id);
      } else {
        setState(() => _selected = null);
      }
    }
  }

  Future<void> _loadRecords(int id) async {
    setState(() => _selected = id);
    final revision = ++_recordRevision;
    await _records.load(() async {
      final result = await widget.api.get('/payroll-periods/$id/records');
      return (
        result,
        result.ok
            ? [
                for (final row in financeRows(result.json))
                  PayrollRecordData.fromJson(row),
              ]
            : null,
      );
    });
    if (mounted &&
        revision == _recordRevision &&
        _records.value?.$1.kind == ApiResultKind.unauthorized) {
      widget.onUnauthorized?.call();
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([_periods, _records]),
    builder: (context, _) {
      if (suppressFinanceBody(_periods.value?.$1) ||
          suppressFinanceBody(_records.value?.$1)) {
        return const SizedBox.shrink();
      }
      final rtl = Directionality.of(context) == TextDirection.rtl;
      String t(String ar, String en) => rtl ? ar : en;
      final loading = _periods.status == FinanceReadStatus.loading;
      final periods = _periods.value?.$2;
      return FinancePageBody(
        eyebrow: t('المالية', 'Finance'),
        title: t('سجلات الرواتب', 'Payroll Records'),
        description: t(
          'راتب كل موظف في فترة، بند بند: الأساسي، البدلات، المكافآت، الخصومات، السلف، والصافي.',
          'Each employee’s pay for the period, item by item: base pay, allowances, bonuses, deductions, advances and net pay.',
        ),
        refreshLabel: loading
            ? t('جارٍ التحديث...', 'Refreshing...')
            : t('تحديث', 'Refresh'),
        onRefresh: loading ? null : _refresh,
        children: [
          FinanceSurface(
            child: Padding(
              padding: const EdgeInsets.only(top: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  FinanceFormGrid(
                    fields: [
                      FinanceDropdown<int>(
                        label: t('فترة الرواتب', 'Payroll Period'),
                        options: {
                          for (final row
                              in periods ?? const <PayrollPeriodRow>[])
                            row.id: row.label,
                        },
                        value: _selected,
                        onSelected: _loadRecords,
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  if (loading)
                    Center(child: Text(t('جارٍ التحميل...', 'Loading...')))
                  else if (periods == null)
                    Center(
                      child: Text(
                        t(
                          offlineText(context, 'تعذّر تحميل فترات الرواتب.'),
                          'Could not load payroll periods.',
                        ),
                      ),
                    )
                  else if (periods.isEmpty)
                    FinanceEmptyState(
                      eyebrow: t('لسه مفيش', 'Nothing yet'),
                      title: t('مفيش فترات رواتب', 'No payroll periods'),
                      description: t(
                        'لازم تكون فيه فترة قبل ما يكون ليها سجلات.',
                        'A period is required before it can have records.',
                      ),
                    )
                  else if (_selected != null)
                    _buildRecords(t),
                ],
              ),
            ),
          ),
        ],
      );
    },
  );

  Widget _buildRecords(String Function(String, String) t) {
    final records = _records.value?.$2;
    if (_records.status == FinanceReadStatus.loading) {
      return Center(
        child: Text(
          t('جارٍ تحميل سجلات الرواتب...', 'Loading payroll records...'),
        ),
      );
    }
    if (records == null) {
      return Center(
        child: Text(
          t('تعذّر تحميل سجلات الرواتب.', 'Could not load payroll records.'),
        ),
      );
    }
    if (records.isEmpty) {
      return Center(
        child: Text(
          t('لا توجد سجلات لهذه الفترة.', 'No records for this period.'),
        ),
      );
    }
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: DataTable(
        columns: [
          for (final name in [
            t('الموظف', 'Employee'),
            t('الأساسي', 'Base'),
            t('البدلات', 'Allowances'),
            t('المكافآت', 'Bonuses'),
            t('الخصومات', 'Deductions'),
            t('السلف', 'Advances'),
            t('الصافي', 'Net'),
          ])
            DataColumn(label: Text(name)),
        ],
        rows: [
          for (final row in records)
            DataRow(
              cells: [
                DataCell(Text('${row.employeeId}')),
                for (final ServerAmount amount in [
                  row.baseSalary,
                  row.allowances,
                  row.bonusTotal,
                  row.deductionTotal,
                  row.advancesDeducted,
                  row.netAmount,
                ])
                  DataCell(
                    Text('${amount.displayTwoDecimals()} ${row.currency}'),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}
