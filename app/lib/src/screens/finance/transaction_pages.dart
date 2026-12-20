// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:gempire_sync/gempire_sync.dart';
import 'package:intl/intl.dart' show DateFormat;

import '../../page_api.dart';
import 'finance_date_field.dart';
import 'finance_dropdown.dart';
import '../offline/offline_copy.dart';
import '../offline/offline_notice.dart';
import 'finance_reader.dart';
import 'finance_snapshot.dart';
import 'finance_widgets.dart';
import 'payment_data.dart';
import 'server_amount.dart';
import 'finance_labels.dart';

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

/// The payment methods the server's own `payment_method` catalog is seeded
/// with (migration 026): cash, bank_transfer, card, wallet, other. No route
/// reads that table, and the web's picker offers exactly these five with
/// these words, so the desktop offers the same five rather than an empty list
/// behind a "not set up yet" note.
const _paymentMethods = <String, (String, String)>{
  'cash': ('نقدًا', 'Cash'),
  'bank_transfer': ('تحويل بنكي', 'Bank Transfer'),
  'card': ('بطاقة', 'Card'),
  'wallet': ('المحفظة', 'Wallet'),
  'other': ('أخرى', 'Other'),
};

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
  final _payee = TextEditingController();
  final _receipt = TextEditingController();
  final _reader = FinanceReader<(ApiResult, int?, List<List<String>>?)>();
  late DateTime _date;
  String _scope = 'company';
  String _status = '';
  String? _method;
  int _revision = 0;
  bool _saving = false, _invalid = false;
  ApiResult? _writeFailure;
  String get _path => widget.expense ? '/expenses' : '/payments';
  String t(String ar, String en) =>
      Directionality.of(context) == TextDirection.rtl ? ar : en;

  @override
  void initState() {
    super.initState();
    _date = DateUtils.dateOnly(widget.today ?? DateTime.now());
    // The web opens the payment picker on cash; the expense picker on no
    // method at all, which the server accepts as an unset field.
    if (!widget.expense) _method = 'cash';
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
      _payee,
      _receipt,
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
              requestStatusLabel(financeValue<String>(row, 'status'), t),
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

  /// Records what was typed. The server takes a decimal as JSON text, so the
  /// amount is checked here and sent exactly as written rather than through a
  /// double; anything that is not a decimal never leaves the window.
  Future<void> _submit() async {
    if (_saving) return;
    final amount = _amount.text.trim();
    final currency = _currency.text.trim();
    final clientId = int.tryParse(_client.text.trim());
    final invalid = amount.isEmpty ||
        ServerAmount.read(amount) == null ||
        currency.length != 3 ||
        (!widget.expense && (clientId == null || clientId < 1));
    if (invalid) {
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
      body: widget.expense
          ? {
              'scope_type': _scope,
              'amount': amount,
              'currency': currency.toUpperCase(),
              'expense_date': iso.format(_date),
              'category': _category.text.trim(),
              'description': _description.text.trim(),
              if (_payee.text.trim().isNotEmpty) 'payee': _payee.text.trim(),
              if (_method != null) 'payment_method': _method,
              if (_receipt.text.trim().isNotEmpty)
                'attachment_reference': _receipt.text.trim(),
            }
          : {
              'client_id': clientId,
              'payment_date': iso.format(_date),
              'amount': amount,
              'currency': currency.toUpperCase(),
              'method': _method ?? 'cash',
              if (_reference.text.trim().isNotEmpty)
                'reference': _reference.text.trim(),
              if (_payee.text.trim().isNotEmpty)
                'payer_description': _payee.text.trim(),
            },
    );
    if (!mounted) return;
    setState(() {
      _saving = false;
      _writeFailure = result.ok ? null : result;
    });
    if (result.kind == ApiResultKind.unauthorized) {
      widget.onUnauthorized?.call();
      return;
    }
    if (result.ok) {
      _amount.clear();
      _reference.clear();
      _receipt.clear();
      _description.clear();
      await _refresh();
    }
  }

  Widget _dateField() =>
      FinanceDateField(label: t('التاريخ', 'Date'), date: _date);
  Widget _amountField() => FinanceField(
    label: t('المبلغ', 'Amount'),
    controller: _amount,
    number: true,
  );
  Widget _currencyField() => FinanceField(
    label: t('العملة', 'Currency'),
    controller: _currency,
  );
  Widget _methodField() => FinanceDropdown<String>(
    label: t('الطريقة', 'Method'),
    options: {
      if (widget.expense) '': t('—', '—'),
      for (final entry in _paymentMethods.entries)
        entry.key: t(entry.value.$1, entry.value.$2),
    },
    value: _method,
    onSelected: (method) => setState(
      () => _method = widget.expense && method.isEmpty ? null : method,
    ),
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
                FinanceFormGrid(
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
                            onSelected: (scope) =>
                                setState(() => _scope = scope),
                          ),
                          _amountField(),
                          _currencyField(),
                          FinanceField(
                            label: t('رمز الفئة', 'Category code'),
                            controller: _category,
                          ),
                          _dateField(),
                        ]
                      : [
                          FinanceField(
                            label: t('معرّف العميل', 'Client ID'),
                            controller: _client,
                            number: true,
                          ),
                          _dateField(),
                          _amountField(),
                          _currencyField(),
                          _methodField(),
                          FinanceField(
                            label: t('المرجع', 'Reference'),
                            controller: _reference,
                          ),
                        ],
                ),
                const SizedBox(height: 40),
                if (widget.expense) ...[
                  FinanceFormGrid(
                    fields: [
                      FinanceField(
                        label: t('الوصف', 'Description'),
                        controller: _description,
                      ),
                      _methodField(),
                      FinanceField(
                        label: t('مدفوع لـ', 'Paid to'),
                        controller: _payee,
                      ),
                      FinanceField(
                        label: t('مرجع الإيصال', 'Receipt reference'),
                        controller: _receipt,
                      ),
                    ],
                  ),
                  const SizedBox(height: 40),
                ],
                if (!widget.expense)
                  FinanceFormGrid(
                    fields: [
                      FinanceField(
                        label: t('مِن مين', 'From (payer)'),
                        controller: _payee,
                      ),
                    ],
                  ),
                if (!widget.expense) const SizedBox(height: 40),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: FinanceButton(
                    label: _saving
                        ? t('جارٍ التسجيل...', 'Saving...')
                        : widget.expense
                        ? t('إرسال المصروف', 'Submit Expense')
                        : t('تسجيل دفعة', 'Record Payment'),
                    onPressed: _saving ? null : _submit,
                  ),
                ),
                if (_invalid)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Text(
                      widget.expense
                          ? t(
                              'اكتب المبلغ ورموز العملة والفئة.',
                              'Enter the amount, the currency code and the category.',
                            )
                          : t(
                              'اكتب معرّف العميل والمبلغ والعملة.',
                              'Enter the client id, the amount and the currency.',
                            ),
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
                if (_writeFailure != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Text(
                      widget.expense
                          ? t(
                              'تعذّر إرسال المصروف.',
                              'Could not submit the expense.',
                            )
                          : t(
                              'تعذّر تسجيل الدفعة.',
                              'Could not record the payment.',
                            ),
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: Theme.of(context).colorScheme.error,
                      ),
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
                  OfflineScope.isOffline(context)
                      ? OfflineEmptyBody(
                          arabic: Directionality.of(context) ==
                              TextDirection.rtl,
                          kind: OfflineClass.notCarried,
                        )
                      : Center(
                          child: Text(t('تعذّر التحميل.', 'Could not load.')),
                        )
                else if (state!.$3!.isEmpty)
                  FinanceEmptyState(
                    eyebrow: t('لا توجد نتائج', 'No results'),
                    title: widget.expense
                        ? t(
                            'لا توجد مصروفات مطابقة لهذه الفلاتر',
                            'No expenses match these filters',
                          )
                        : t(
                            'لم يتم تسجيل أي مدفوعات بعد',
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
