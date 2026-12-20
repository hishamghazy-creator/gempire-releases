// ignore_for_file: deprecated_member_use

import '../offline/offline_notice.dart';
import 'package:flutter/material.dart';
import 'package:gempire_sync/gempire_sync.dart';
import 'package:intl/intl.dart' show DateFormat;

import '../../page_api.dart';
import 'finance_date_field.dart';
import 'finance_reader.dart';
import 'finance_snapshot.dart';
import 'finance_widgets.dart';
import 'payroll_people.dart';
import 'finance_labels.dart';

/// Blank while the amber strip is already saying there is no connection.
String offlineText(BuildContext context, String text) =>
    OfflineScope.isOffline(context) ? '' : text;

class FinancialPeriodsPage extends StatelessWidget {
  const FinancialPeriodsPage({
    super.key,
    required this.api,
    this.onUnauthorized,
    this.today,
  });
  final PageApi api;
  final VoidCallback? onUnauthorized;
  final DateTime? today;

  @override
  Widget build(BuildContext context) => _PeriodsPage(
    key: ObjectKey(api),
    api: api,
    onUnauthorized: onUnauthorized,
    today: today,
  );
}

class PayrollPage extends StatelessWidget {
  const PayrollPage({
    super.key,
    required this.api,
    this.onUnauthorized,
    this.today,
  });
  final PageApi api;
  final VoidCallback? onUnauthorized;
  final DateTime? today;

  @override
  Widget build(BuildContext context) => _PeriodsPage(
    key: ObjectKey(api),
    api: api,
    onUnauthorized: onUnauthorized,
    today: today,
    payroll: true,
  );
}

class PayrollPeriodRow {
  PayrollPeriodRow.fromJson(Map<String, Object?> row, {required bool payroll})
    : id = financeValue<int>(
        row,
        payroll ? 'payroll_period_id' : 'financial_period_id',
      ),
      label = financeValue<String>(row, 'period_label'),
      start = financeValue<String>(row, 'period_start'),
      end = financeValue<String>(row, 'period_end'),
      status = financeValue<String>(row, 'status');
  final int id;
  final String label, start, end, status;
}

class _PeriodsPage extends StatefulWidget {
  const _PeriodsPage({
    super.key,
    required this.api,
    required this.onUnauthorized,
    required this.today,
    this.payroll = false,
  });
  final PageApi api;
  final VoidCallback? onUnauthorized;
  final DateTime? today;
  final bool payroll;

  @override
  State<_PeriodsPage> createState() => _PeriodsPageState();
}

class _PeriodsPageState extends State<_PeriodsPage> {
  final _label = TextEditingController();
  final _reader = FinanceReader<(ApiResult, List<PayrollPeriodRow>?)>();
  late DateTime _start, _end;
  bool _saving = false, _invalid = false;
  ApiResult? _writeFailure;
  int _revision = 0;
  String get _path =>
      widget.payroll ? '/payroll-periods' : '/financial-periods';
  String t(String ar, String en) =>
      Directionality.of(context) == TextDirection.rtl ? ar : en;

  @override
  void initState() {
    super.initState();
    _start = _end = DateUtils.dateOnly(widget.today ?? DateTime.now());
    _refresh();
  }

  @override
  void dispose() {
    _label.dispose();
    _reader.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    final revision = ++_revision;
    await _reader.load(() async {
      final result = await widget.api.get(_path);
      return (
        result,
        result.ok
            ? [
                for (final row in financeRows(result.json))
                  PayrollPeriodRow.fromJson(row, payroll: widget.payroll),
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

  Future<void> _create() async {
    if (_saving || _reader.value?.$2 == null) return;
    final label = _label.text.trim();
    if (label.isEmpty || _end.isBefore(_start)) {
      setState(() {
        _invalid = true;
        _writeFailure = null;
      });
      return;
    }
    setState(() {
      _saving = true;
      _invalid = false;
      _writeFailure = null;
    });
    final iso = DateFormat('yyyy-MM-dd', 'en_US');
    final result = await widget.api.post(
      _path,
      body: {
        'period_label': label,
        'period_start': iso.format(_start),
        'period_end': iso.format(_end),
      },
    );
    if (!mounted) return;
    setState(() {
      _saving = false;
      _writeFailure = result.ok ? null : result;
    });
    if (result.kind == ApiResultKind.unauthorized) {
      widget.onUnauthorized?.call();
    }
    if (result.ok) await _refresh();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _reader,
    builder: (context, _) {
      final result = _reader.value?.$1;
      if (suppressFinanceBody(result) || suppressFinanceBody(_writeFailure)) {
        return const SizedBox.shrink();
      }
      final rows = _reader.value?.$2;
      final loading = _reader.status == FinanceReadStatus.loading;
      return FinancePageBody(
        eyebrow: t('الدفعة 12', 'Batch 12'),
        title: widget.payroll
            ? t('الرواتب', 'Payroll')
            : t('الفترات المالية', 'Financial Periods'),
        description: widget.payroll
            ? t(
                'مسودة ← تمت المراجعة ← معتمدة ← مدفوعة. لا يجوز للمراجع أن يعتمد أيضًا. لا تصبح الفترة «مدفوعة» إلا بعد أن يُدفع فعلًا لكل موظف فيها.',
                'Draft → Reviewed → Approved → Paid. A reviewer cannot also approve. A period is paid only when every employee in it has been paid.',
              )
            : t(
                'يؤدي إغلاق فترة إلى قفل كل عملية كتابة مالية يقع تاريخها ضمنها — لكل جهة فاعلة، بما في ذلك المسؤول التقني.',
                'Closing a period locks every finance write dated within it, for every actor, including the technical administrator.',
              ),
        descriptionLines: widget.payroll ? 2 : 1,
        refreshLabel: loading
            ? t('جارٍ التحديث...', 'Refreshing...')
            : t('تحديث', 'Refresh'),
        onRefresh: loading || _saving ? null : _refresh,
        children: [
          FinancePanel(
            eyebrow: widget.payroll
                ? t('فترة رواتب جديدة', 'New Payroll Period')
                : t('فترة جديدة', 'New Period'),
            title: t('إنشاء', 'Create'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                FinanceFormGrid(
                  fields: [
                    FinanceField(
                      label: t('التسمية', 'Label'),
                      controller: _label,
                    ),
                    FinanceDateField(
                      label: t('بدء', 'Start'),
                      date: _start,
                      onChanged: (value) => setState(() => _start = value),
                    ),
                    FinanceDateField(
                      label: t('نهاية', 'End'),
                      date: _end,
                      onChanged: (value) => setState(() => _end = value),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: FinanceButton(
                    label: _saving
                        ? t('جارٍ الإنشاء...', 'Creating...')
                        : t('إنشاء فترة', 'Create Period'),
                    onPressed: _saving || loading || rows == null
                        ? null
                        : _create,
                  ),
                ),
                if (_invalid)
                  Text(
                    t(
                      'أدخل التسمية وتأكد أن النهاية ليست قبل البدء.',
                      'Enter a label and check that the end is not before the start.',
                    ),
                  ),
                if (_writeFailure != null)
                  Text(
                    t('تعذّر إنشاء الفترة.', 'Could not create the period.'),
                  ),
              ],
            ),
          ),
          FinancePanel(
            eyebrow: t('الفترات', 'Periods'),
            title: widget.payroll
                ? t('فترات الرواتب', 'Payroll Periods')
                : t('كل الفترات المالية', 'All Financial Periods'),
            child: loading
                ? Center(child: Text(t('جارٍ التحميل...', 'Loading...')))
                : rows == null
                ? Center(
                    child: Text(
                      offlineText(context, t('تعذّر تحميل الفترات.', 'Could not load periods.')),
                    ),
                  )
                : rows.isEmpty
                ? Center(
                    child: Text(
                      widget.payroll
                          ? t('لا توجد فترات رواتب', 'No payroll periods')
                          : t(
                              'لا توجد فترات مالية بعد',
                              'No financial periods defined yet',
                            ),
                    ),
                  )
                : SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: DataTable(
                      columns: [
                        for (final title in [
                          t('الفترة', 'Period'),
                          t('المدة', 'Range'),
                          t('الحالة', 'Status'),
                        ])
                          DataColumn(label: Text(title)),
                      ],
                      rows: [
                        for (final row in rows)
                          DataRow(
                            cells: [
                              DataCell(Text(row.label)),
                              // A range reads start-to-end whatever the
                              // paragraph direction; bidi reordered it the
                              // other way round in Arabic.
                              DataCell(
                                Text(
                                  '${row.start} - ${row.end}',
                                  textDirection: TextDirection.ltr,
                                ),
                              ),
                              DataCell(Text(periodStatusLabel(row.status, t))),
                            ],
                          ),
                      ],
                    ),
                  ),
          ),
          // The web's Payroll section carries these four under the periods:
          // one employee's pay, then the bonuses, the deductions and the
          // advances that make it up.
          if (widget.payroll) ...[
            EmployeePayCard(
              api: widget.api,
              onUnauthorized: widget.onUnauthorized,
            ),
            PayAdjustmentCard(
              api: widget.api,
              bonuses: true,
              onUnauthorized: widget.onUnauthorized,
            ),
            PayAdjustmentCard(
              api: widget.api,
              bonuses: false,
              onUnauthorized: widget.onUnauthorized,
            ),
            AdvancesCard(
              api: widget.api,
              onUnauthorized: widget.onUnauthorized,
            ),
          ],
        ],
      );
    },
  );
}
