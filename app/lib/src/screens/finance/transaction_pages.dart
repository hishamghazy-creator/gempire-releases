// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:gempire_sync/gempire_sync.dart';

import '../../page_api.dart';
import 'finance_date_field.dart';
import 'finance_dropdown.dart';
import 'finance_reader.dart';
import 'finance_snapshot.dart';
import 'finance_widgets.dart';
import 'payment_data.dart';
import 'server_amount.dart';

class PaymentsPage extends StatelessWidget {
  const PaymentsPage({
    super.key,
    required this.api,
    this.onUnauthorized,
    this.today,
  });
  final PageApi api;
  final VoidCallback? onUnauthorized;
  final DateTime? today;

  @override
  Widget build(BuildContext context) => _TransactionPage(
    key: ObjectKey(api),
    api: api,
    onUnauthorized: onUnauthorized,
    today: today,
  );
}

class ExpensesPage extends StatelessWidget {
  const ExpensesPage({
    super.key,
    required this.api,
    this.onUnauthorized,
    this.today,
  });
  final PageApi api;
  final VoidCallback? onUnauthorized;
  final DateTime? today;

  @override
  Widget build(BuildContext context) => _TransactionPage(
    key: ObjectKey(api),
    api: api,
    onUnauthorized: onUnauthorized,
    today: today,
    expense: true,
  );
}

class _TransactionPage extends StatefulWidget {
  const _TransactionPage({
    super.key,
    required this.api,
    required this.onUnauthorized,
    required this.today,
    this.expense = false,
  });
  final PageApi api;
  final VoidCallback? onUnauthorized;
  final DateTime? today;
  final bool expense;

  @override
  State<_TransactionPage> createState() => _TransactionPageState();
}

class _TransactionPageState extends State<_TransactionPage> {
  final _client = TextEditingController(text: '0');
  final _amount = TextEditingController();
  final _currency = TextEditingController(text: 'USD');
  final _reference = TextEditingController();
  final _category = TextEditingController();
  final _description = TextEditingController();
  final _reader = FinanceReader<(ApiResult, int?, List<List<String>>?)>();
  late DateTime _date;
  String _scope = 'company';
  String _status = '';
  int _revision = 0;
  String get _path => widget.expense ? '/expenses' : '/payments';
  String t(String ar, String en) =>
      Directionality.of(context) == TextDirection.rtl ? ar : en;

  @override
  void initState() {
    super.initState();
    _date = DateUtils.dateOnly(widget.today ?? DateTime.now());
    _refresh();
  }

  @override
  void dispose() {
    for (final controller in [
      _client,
      _amount,
      _currency,
      _reference,
      _category,
      _description,
    ]) {
      controller.dispose();
    }
    _reader.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    final revision = ++_revision;
    final status = _status;
    await _reader.load(() async {
      final result = await widget.api.get(
        _path,
        query: {if (widget.expense && status.isNotEmpty) 'status': status},
      );
      if (!result.ok) return (result, null, null);
      if (!widget.expense) {
        final list = PaymentList.fromJson(result.json);
        return (
          result,
          list.total,
          [
            for (final row in list.items)
              [
                '${row.clientId}',
                row.paymentDate,
                '${row.amount.displayTwoDecimals()} ${row.currency}',
                row.remainingAmount.displayTwoDecimals(),
                row.status,
              ],
          ],
        );
      }
      final envelope = financeObject(result.json);
      return (
        result,
        financeValue<int>(envelope, 'total'),
        [
          for (final row in financeRows(envelope['items']))
            [
              financeValue<String>(row, 'scope_type'),
              financeValue<String>(row, 'category'),
              _expenseAmount(row),
              financeValue<String>(row, 'status'),
            ],
        ],
      );
    });
    if (mounted &&
        revision == _revision &&
        _reader.value?.$1.kind == ApiResultKind.unauthorized) {
      widget.onUnauthorized?.call();
    }
  }

  String _expenseAmount(Map<String, Object?> row) {
    final amount = ServerAmount.read(financeValue<String>(row, 'amount'));
    if (amount == null) throw const FormatException('Invalid expense amount');
    return '${amount.displayTwoDecimals()} ${financeValue<String>(row, 'currency')}';
  }

  Widget _dateField() =>
      FinanceDateField(label: t('التاريخ', 'Date'), date: _date);
  Widget _amountField() => FinanceField(
    label: t('المبلغ', 'Amount'),
    controller: _amount,
    enabled: false,
  );
  Widget _currencyField() => FinanceField(
    label: t('العملة', 'Currency'),
    controller: _currency,
    enabled: false,
  );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _reader,
    builder: (context, _) {
      final state = _reader.value;
      if (suppressFinanceBody(state?.$1)) return const SizedBox.shrink();
      final loading = _reader.status == FinanceReadStatus.loading;
      final title = widget.expense
          ? t('المصروفات', 'Expenses')
          : t('المدفوعات', 'Payments');
      return FinancePageBody(
        eyebrow: t('الدفعة 12', 'Batch 12'),
        title: title,
        description: widget.expense
            ? t(
                'مصروفات الشركة / المشروع / العميل / الموظف. لا يجوز لمقدّم الطلب أبدًا اعتماد مصروفه الخاص.',
                'Company / Project / Client / Employee expenses. The requester may never approve their own expense.',
              )
            : t(
                'يمكن لدفعة واحدة أن تُوزّع على عدة فواتير. الإلغاء يحافظ على السجل التاريخي — ولا يحذف السجل الأصلي أبدًا.',
                'One payment may allocate across multiple invoices. Reversal preserves history and never deletes the original record.',
              ),
        refreshLabel: loading
            ? t('جارٍ التحديث...', 'Refreshing...')
            : t('تحديث', 'Refresh'),
        onRefresh: loading ? null : _refresh,
        children: [
          FinancePanel(
            eyebrow: widget.expense
                ? t('مصروف جديد', 'New Expense')
                : t('دفعة جديدة', 'New Payment'),
            title: widget.expense
                ? t('إرسال للاعتماد', 'Submit for approval')
                : t('تسجيل دفعة', 'Record a Payment'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  widget.expense
                      ? t(
                          'إرسال المصروفات غير متاح. يجب إعداد فئات المصروفات وطرق الدفع والحسابات المالية أولًا.',
                          'Expense submission is unavailable until expense categories, payment methods and financial accounts are set up.',
                        )
                      : t(
                          'تسجيل المدفوعات غير متاح. يجب إعداد طرق الدفع والحسابات المالية أولًا.',
                          'Payment recording is unavailable until payment methods and financial accounts are set up.',
                        ),
                ),
                const SizedBox(height: 18),
                ExcludeFocus(
                  child: IgnorePointer(
                    child: FinanceFormGrid(
                      fields: widget.expense
                          ? [
                              FinanceDropdown<String>(
                                label: t('النطاق', 'Scope'),
                                options: {
                                  'company': t('الشركة', 'Company'),
                                  'project': t('المشروع', 'Project'),
                                  'client': t('العميل', 'Client'),
                                  'employee': t('الموظف', 'Employee'),
                                },
                                value: _scope,
                                enabled: false,
                                onSelected: (scope) =>
                                    setState(() => _scope = scope),
                              ),
                              _amountField(),
                              _currencyField(),
                              FinanceField(
                                label: t('رمز الفئة', 'Category code'),
                                controller: _category,
                                enabled: false,
                              ),
                              _dateField(),
                            ]
                          : [
                              FinanceField(
                                label: t('معرّف العميل', 'Client ID'),
                                controller: _client,
                                enabled: false,
                                number: true,
                              ),
                              _dateField(),
                              _amountField(),
                              _currencyField(),
                              FinanceDropdown<String>(
                                label: t('الطريقة', 'Method'),
                                options: const {},
                                value: null,
                                onSelected: (_) {},
                              ),
                              FinanceField(
                                label: t('المرجع', 'Reference'),
                                controller: _reference,
                                enabled: false,
                              ),
                            ],
                    ),
                  ),
                ),
                if (widget.expense) ...[
                  const SizedBox(height: 40),
                  FinanceField(
                    label: t('الوصف', 'Description'),
                    controller: _description,
                    enabled: false,
                  ),
                ],
                const SizedBox(height: 20),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: FinanceButton(
                    label: widget.expense
                        ? t('إرسال المصروف', 'Submit Expense')
                        : t('تسجيل الدفعة', 'Record Payment'),
                  ),
                ),
              ],
            ),
          ),
          FinancePanel(
            eyebrow: widget.expense ? t('الفلاتر', 'Filters') : title,
            title: widget.expense ? title : t('السجل', 'History'),
            trailing: state?.$2 == null
                ? null
                : FinanceCountChip(
                    t('الإجمالي ${state!.$2}', '${state.$2} total'),
                  ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (widget.expense) ...[
                  FinanceFormGrid(
                    fields: [
                      FinanceDropdown<String>(
                        label: t('الحالة', 'Status'),
                        options: {
                          '': t('الكل', 'All'),
                          'pending': t('قيد الانتظار', 'Pending'),
                          'approved': t('معتمد', 'Approved'),
                          'rejected': t('مرفوض', 'Rejected'),
                        },
                        value: _status,
                        onSelected: (value) {
                          if (_status == value) return;
                          setState(() => _status = value);
                          _refresh();
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                ],
                if (loading)
                  Center(child: Text(t('جارٍ التحميل...', 'Loading...')))
                else if (state?.$3 == null)
                  Center(child: Text(t('تعذّر التحميل.', 'Could not load.')))
                else if (state!.$3!.isEmpty)
                  FinanceEmptyState(
                    eyebrow: t('لا توجد نتائج', 'No results'),
                    title: widget.expense
                        ? t(
                            'لا توجد مصروفات مطابقة لهذه الفلاتر',
                            'No expenses match these filters',
                          )
                        : t(
                            'لا توجد مدفوعات مسجّلة حتى الآن',
                            'No payments recorded yet',
                          ),
                    description: '',
                  )
                else
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: DataTable(
                      columns: [
                        for (final label
                            in widget.expense
                                ? [
                                    t('النطاق', 'Scope'),
                                    t('الفئة', 'Category'),
                                    t('المبلغ', 'Amount'),
                                    t('الحالة', 'Status'),
                                  ]
                                : [
                                    t('العميل', 'Client'),
                                    t('التاريخ', 'Date'),
                                    t('المبلغ', 'Amount'),
                                    t('المتبقي', 'Remaining'),
                                    t('الحالة', 'Status'),
                                  ])
                          DataColumn(label: Text(label)),
                      ],
                      rows: [
                        for (final row in state.$3!)
                          DataRow(
                            cells: [
                              for (final cell in row) DataCell(Text(cell)),
                            ],
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      );
    },
  );
}
