// Keep Material aligned with the application dependency.
// ignore_for_file: deprecated_member_use

/// The four payroll cards the web's Payroll section carries: the one-employee
/// pay lookup, bonuses, deductions, and advances.
///
/// Field names are the API's own response models:
///
/// * `GET /payroll/employees/{id}/salary-structures` -> a bare array of
///   `{salary_structure_id, employee_user_id, base_salary, allowances,
///   recurring_additions, recurring_deductions, currency, effective_date,
///   created_by_user_id, created_at}`, newest effective first
/// * `GET /bonuses?employee_user_id=` and `GET /deductions?employee_user_id=`
///   -> `[{bonus_id | deduction_id, employee_user_id, payroll_period_id,
///   amount, currency, reason, requested_by_user_id, approved_by_user_id,
///   status, created_at}]`
/// * `GET /employees/{id}/advances` -> `[{advance_id, employee_user_id,
///   amount, currency, advance_date, repayment_start_date,
///   repayment_schedule, status, approved_by_user_id, requested_by_user_id,
///   remaining_balance, created_at}]`
/// * `GET /internal/employees` -> `{items: [{user_id, name, ...}]}`
library;

import 'package:flutter/material.dart';
import 'package:gempire_sync/gempire_sync.dart';

import '../../design/desktop_tokens.dart';
import '../../page_api.dart';
import 'finance_dropdown.dart';
import 'finance_reader.dart';
import 'finance_snapshot.dart';
import 'finance_widgets.dart';
import 'server_amount.dart';

/// One bonus or deduction row. The two tables have the same shape; only the
/// id column's name differs, and nothing on this screen prints an id.
class PayAdjustmentRow {
  PayAdjustmentRow.fromJson(Map<String, Object?> json, {required String idKey})
    : id = financeValue<int>(json, idKey),
      employeeUserId = financeValue<int>(json, 'employee_user_id'),
      amount = _amount(json, 'amount'),
      currency = financeValue<String>(json, 'currency'),
      reason = json['reason'] is String ? json['reason']! as String : '',
      status = financeValue<String>(json, 'status');
  final int id, employeeUserId;
  final ServerAmount amount;
  final String currency, reason, status;

  static ServerAmount _amount(Map<String, Object?> json, String key) {
    final value = ServerAmount.read(json[key]);
    if (value == null) throw FormatException('Invalid $key');
    return value;
  }
}

/// One advance row. `remaining_balance` is the server's own figure — the
/// amount less every repayment — and is never recomputed here.
class AdvanceRow {
  AdvanceRow.fromJson(Map<String, Object?> json)
    : id = financeValue<int>(json, 'advance_id'),
      amount = _amount(json, 'amount'),
      currency = financeValue<String>(json, 'currency'),
      remaining = _amount(json, 'remaining_balance'),
      status = financeValue<String>(json, 'status');
  final int id;
  final ServerAmount amount, remaining;
  final String currency, status;

  static ServerAmount _amount(Map<String, Object?> json, String key) {
    final value = ServerAmount.read(json[key]);
    if (value == null) throw FormatException('Invalid $key');
    return value;
  }
}

/// What one employee is owed and what is outstanding against them.
class EmployeePay {
  const EmployeePay({
    this.baseSalary,
    this.bonus,
    this.deduction,
    this.advance,
    this.currency,
  });
  final ServerAmount? baseSalary, bonus, deduction, advance;
  final String? currency;
}

/// The pay lookup, as the web draws it: an id in, four figures out.
///
/// The figures are the ones payroll would act on: the newest salary structure's
/// base pay, and the totals of the *approved* bonuses and deductions for that
/// employee. An advance is its remaining balance, which is what is still to be
/// repaid. A section that cannot be read leaves its own figure unavailable
/// rather than printing a zero.
class EmployeePayCard extends StatefulWidget {
  const EmployeePayCard({super.key, required this.api, this.onUnauthorized});
  final PageApi api;
  final VoidCallback? onUnauthorized;

  @override
  State<EmployeePayCard> createState() => _EmployeePayCardState();
}

class _EmployeePayCardState extends State<EmployeePayCard> {
  final _employee = TextEditingController();
  final _reader = FinanceReader<(ApiResult, EmployeePay?)>();
  bool _invalid = false;

  @override
  void dispose() {
    _employee.dispose();
    _reader.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final id = int.tryParse(_employee.text.trim());
    if (id == null || id < 1) {
      setState(() => _invalid = true);
      return;
    }
    setState(() => _invalid = false);
    await _reader.load(() async {
      final answers = await Future.wait([
        widget.api.get('/payroll/employees/$id/salary-structures'),
        widget.api.get('/bonuses', query: {'employee_user_id': '$id'}),
        widget.api.get('/deductions', query: {'employee_user_id': '$id'}),
        widget.api.get('/employees/$id/advances'),
      ]);
      final first = answers.first;
      if (first.kind == ApiResultKind.unauthorized) return (first, null);
      if (!first.ok) return (first, null);
      ServerAmount? base;
      String? currency;
      final structures = _rows(first.json) ?? const [];
      String? newest;
      for (final row in structures) {
        final effective = row['effective_date'];
        final when = effective is String ? effective : '';
        if (newest == null || when.compareTo(newest) > 0) {
          newest = when;
          final value = ServerAmount.read(row['base_salary']);
          if (value != null) base = value;
          final code = row['currency'];
          if (code is String && code.isNotEmpty) currency = code;
        }
      }
      final bonus = _totalOf(
        answers[1],
        'amount',
        onlyStatus: 'approved',
      );
      final deduction = _totalOf(
        answers[2],
        'amount',
        onlyStatus: 'approved',
      );
      final advance = _totalOf(
        answers[3],
        'remaining_balance',
        onlyStatus: 'approved',
      );
      currency ??=
          _firstCurrency(answers[1]) ??
          _firstCurrency(answers[2]) ??
          _firstCurrency(answers[3]);
      return (
        first,
        EmployeePay(
          baseSalary: base,
          bonus: bonus,
          deduction: deduction,
          advance: advance,
          currency: currency,
        ),
      );
    });
    if (mounted && _reader.value?.$1.kind == ApiResultKind.unauthorized) {
      widget.onUnauthorized?.call();
    }
  }

  /// The sum of the rows' own figures, in cents, never in a double. A row
  /// the server sent an unreadable amount for makes the whole total
  /// unavailable rather than silently dropping it.
  ServerAmount? _totalOf(
    ApiResult answer,
    String key, {
    String? onlyStatus,
  }) {
    if (!answer.ok) return null;
    final rows = _rows(answer.json);
    if (rows == null) return null;
    var cents = BigInt.zero;
    for (final row in rows) {
      if (onlyStatus != null && row['status'] != onlyStatus) continue;
      final value = ServerAmount.read(row[key]);
      if (value == null) return null;
      cents += _cents(value);
    }
    return _fromCents(cents);
  }

  BigInt _cents(ServerAmount value) {
    final text = value.displayTwoDecimals().replaceAll(',', '');
    final negative = text.startsWith('-');
    final parts = (negative ? text.substring(1) : text).split('.');
    final cents =
        BigInt.parse(parts[0]) * BigInt.from(100) + BigInt.parse(parts[1]);
    return negative ? -cents : cents;
  }

  ServerAmount? _fromCents(BigInt cents) {
    final whole = cents.abs() ~/ BigInt.from(100);
    final fraction = (cents.abs() % BigInt.from(100)).toString().padLeft(2, '0');
    return ServerAmount.read('${cents.isNegative ? '-' : ''}$whole.$fraction');
  }

  String? _firstCurrency(ApiResult answer) {
    if (!answer.ok) return null;
    final rows = _rows(answer.json);
    if (rows == null) return null;
    for (final row in rows) {
      final code = row['currency'];
      if (code is String && code.isNotEmpty) return code;
    }
    return null;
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
      final theme = Theme.of(context);
      final loading = _reader.status == FinanceReadStatus.loading;
      final answer = _reader.value?.$1;
      final pay = _reader.value?.$2;
      String figure(ServerAmount? amount) {
        if (amount == null) return '-';
        final shown = amount.displayTwoDecimals();
        final currency = pay?.currency;
        return currency == null ? shown : '$shown $currency';
      }

      return FinancePanel(
        eyebrow: t('الموظف', 'Employee'),
        title: t(
          'الراتب، المكافأة، الخصم، السلفة',
          'Salary, Bonus, Deduction, Advance',
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            FinanceFormGrid(
              fields: [
                FinanceField(
                  label: t('معرّف مستخدم الموظف', 'Employee User ID'),
                  controller: _employee,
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
                    'اكتب معرّف موظف صحيح.',
                    'Enter a valid employee id.',
                  ),
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: DesktopTokens.danger,
                  ),
                ),
              ),
            if (answer != null && !answer.ok)
              Padding(
                padding: const EdgeInsets.only(top: DesktopTokens.space12),
                child: Text(
                  t(
                    'تعذّر تحميل بيانات الموظف.',
                    'Could not load this employee’s pay.',
                  ),
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: DesktopTokens.danger,
                  ),
                ),
              ),
            if (pay != null) ...[
              const SizedBox(height: DesktopTokens.space24),
              Wrap(
                spacing: DesktopTokens.space24,
                runSpacing: DesktopTokens.space16,
                children: [
                  _PayFigure(
                    label: t('الراتب', 'Salary'),
                    value: figure(pay.baseSalary),
                  ),
                  _PayFigure(
                    label: t('المكافأة', 'Bonus'),
                    value: figure(pay.bonus),
                  ),
                  _PayFigure(
                    label: t('الخصم', 'Deduction'),
                    value: figure(pay.deduction),
                  ),
                  _PayFigure(
                    label: t('السلفة', 'Advance'),
                    value: figure(pay.advance),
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

/// The bonuses and deductions lists: the same table, one word apart.
class PayAdjustmentCard extends StatefulWidget {
  const PayAdjustmentCard({
    super.key,
    required this.api,
    required this.bonuses,
    this.onUnauthorized,
  });
  final PageApi api;
  final bool bonuses;
  final VoidCallback? onUnauthorized;

  @override
  State<PayAdjustmentCard> createState() => _PayAdjustmentCardState();
}

class _PayAdjustmentCardState extends State<PayAdjustmentCard> {
  final _reader = FinanceReader<(ApiResult, List<PayAdjustmentRow>?)>();
  String _status = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _reader.dispose();
    super.dispose();
  }

  String get _path => widget.bonuses ? '/bonuses' : '/deductions';

  Future<void> _load() async {
    await _reader.load(() async {
      final result = await widget.api.get(
        _path,
        query: {if (_status.isNotEmpty) 'status': _status},
      );
      if (!result.ok) return (result, null);
      final rows = _rows(result.json);
      if (rows == null) return (result, null);
      return (
        result,
        [
          for (final row in rows)
            PayAdjustmentRow.fromJson(
              row,
              idKey: widget.bonuses ? 'bonus_id' : 'deduction_id',
            ),
        ],
      );
    });
    if (mounted && _reader.value?.$1.kind == ApiResultKind.unauthorized) {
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
      final rows = _reader.value?.$2;
      return FinancePanel(
        eyebrow: t('المالية', 'Finance'),
        title: widget.bonuses
            ? t('المكافآت', 'Bonuses')
            : t('الخصومات', 'Deductions'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              widget.bonuses
                  ? t(
                      'كل مكافأة اتطلبت، لمين، وهل اتعمدت.',
                      'Every bonus asked for, who it is for, and whether it was approved.',
                    )
                  : t(
                      'كل خصم اتطلب، لمين، وهل اتعمد.',
                      'Every deduction asked for, who it is for, and whether it was approved.',
                    ),
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: DesktopTokens.meta,
              ),
            ),
            const SizedBox(height: DesktopTokens.space20),
            FinanceFormGrid(
              fields: [
                FinanceDropdown<String>(
                  label: t('الحالة', 'Status'),
                  options: {
                    '': t('كل الحالات', 'All statuses'),
                    'pending': t('قيد الانتظار', 'Pending'),
                    'approved': t('معتمد', 'Approved'),
                    'rejected': t('مرفوض', 'Rejected'),
                  },
                  value: _status,
                  onSelected: (value) {
                    if (_status == value) return;
                    setState(() => _status = value);
                    _load();
                  },
                ),
              ],
            ),
            const SizedBox(height: DesktopTokens.space24),
            if (loading)
              Center(child: Text(t('جارٍ التحميل...', 'Loading...')))
            else if (rows == null)
              Center(
                child: Text(
                  widget.bonuses
                      ? t(
                          'مش قادرين نجيب المكافآت',
                          'Could not load the bonuses',
                        )
                      : t(
                          'مش قادرين نجيب الخصومات',
                          'Could not load the deductions',
                        ),
                ),
              )
            else if (rows.isEmpty)
              FinanceEmptyState(
                eyebrow: t('لسه مفيش', 'Nothing yet'),
                title: widget.bonuses
                    ? t('مفيش مكافآت مسجلة', 'No bonuses recorded')
                    : t('مفيش خصومات مسجلة', 'No deductions recorded'),
                description: widget.bonuses
                    ? t(
                        'أي مكافأة تتطلب من التطبيق تظهر هنا.',
                        'A bonus asked for in the app appears here.',
                      )
                    : t(
                        'أي خصم يتطلب من التطبيق يظهر هنا.',
                        'A deduction asked for in the app appears here.',
                      ),
              )
            else
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: DataTable(
                  columns: [
                    for (final label in [
                      t('الموظف', 'Employee'),
                      t('المبلغ', 'Amount'),
                      t('الحالة', 'Status'),
                    ])
                      DataColumn(label: Text(label)),
                  ],
                  rows: [
                    for (final row in rows)
                      DataRow(
                        cells: [
                          DataCell(Text('${row.employeeUserId}')),
                          DataCell(
                            Text(
                              '${row.amount.displayTwoDecimals()} ${row.currency}',
                            ),
                          ),
                          DataCell(Text(_statusLabel(row.status, t))),
                        ],
                      ),
                  ],
                ),
              ),
          ],
        ),
      );
    },
  );
}

/// What an employee took in advance and what is left to repay. The backend
/// lists advances for one person at a time, so the card asks for the employee
/// first.
class AdvancesCard extends StatefulWidget {
  const AdvancesCard({super.key, required this.api, this.onUnauthorized});
  final PageApi api;
  final VoidCallback? onUnauthorized;

  @override
  State<AdvancesCard> createState() => _AdvancesCardState();
}

class _AdvancesCardState extends State<AdvancesCard> {
  final _people = FinanceReader<(ApiResult, Map<int, String>?)>();
  final _reader = FinanceReader<(ApiResult, List<AdvanceRow>?)>();
  int? _selected;

  @override
  void initState() {
    super.initState();
    _loadPeople();
  }

  @override
  void dispose() {
    _people.dispose();
    _reader.dispose();
    super.dispose();
  }

  Future<void> _loadPeople() async {
    await _people.load(() async {
      final result = await widget.api.get('/internal/employees');
      if (!result.ok) return (result, null);
      final items = result.map?['items'];
      if (items is! List) return (result, null);
      return (
        result,
        {
          for (final row in items)
            if (row is Map)
              if (row['user_id'] is int)
                row['user_id'] as int: '${row['name'] ?? ''}',
        },
      );
    });
  }

  Future<void> _loadAdvances(int id) async {
    setState(() => _selected = id);
    await _reader.load(() async {
      final result = await widget.api.get('/employees/$id/advances');
      if (!result.ok) return (result, null);
      final rows = _rows(result.json);
      if (rows == null) return (result, null);
      return (result, [for (final row in rows) AdvanceRow.fromJson(row)]);
    });
    if (mounted && _reader.value?.$1.kind == ApiResultKind.unauthorized) {
      widget.onUnauthorized?.call();
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([_people, _reader]),
    builder: (context, _) {
      if (suppressFinanceBody(_people.value?.$1) ||
          suppressFinanceBody(_reader.value?.$1)) {
        return const SizedBox.shrink();
      }
      final rtl = Directionality.of(context) == TextDirection.rtl;
      String t(String ar, String en) => rtl ? ar : en;
      final theme = Theme.of(context);
      final people = _people.value?.$2;
      final loading = _reader.status == FinanceReadStatus.loading;
      final rows = _reader.value?.$2;
      return FinancePanel(
        eyebrow: t('المالية', 'Finance'),
        title: t('السُلف', 'Advances'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              t(
                'الموظف خد قد إيه سلفة، وفاضل يرد قد إيه.',
                'What an employee took in advance and what is left to repay.',
              ),
              style: theme.textTheme.bodyMedium?.copyWith(
                color: DesktopTokens.meta,
              ),
            ),
            const SizedBox(height: DesktopTokens.space20),
            FinanceFormGrid(
              fields: [
                FinanceDropdown<int>(
                  label: t('الموظف', 'Employee'),
                  options: {
                    for (final entry in (people ?? const <int, String>{}).entries)
                      entry.key: entry.value,
                  },
                  value: _selected,
                  onSelected: _loadAdvances,
                ),
              ],
            ),
            const SizedBox(height: DesktopTokens.space24),
            if (_selected == null)
              FinanceEmptyState(
                eyebrow: t('اختار الأول', 'Choose first'),
                title: t('اختار موظف', 'Pick an employee'),
                description: t(
                  'السلف بتتسجل لكل موظف لوحده: النظام بيرجعها لشخص واحد في المرة.',
                  'Advances are per employee: the backend lists them for one person at a time.',
                ),
              )
            else if (loading)
              Center(child: Text(t('جارٍ التحميل...', 'Loading...')))
            else if (rows == null)
              Center(
                child: Text(t('مش قادرين نجيب السلف', 'Could not load advances')),
              )
            else if (rows.isEmpty)
              FinanceEmptyState(
                eyebrow: t('لسه مفيش', 'Nothing yet'),
                title: t('مفيش سلف للموظف ده', 'No advances for this employee'),
                description: t(
                  'أي سلفة تتطلب من التطبيق تظهر هنا.',
                  'An advance asked for in the app appears here.',
                ),
              )
            else
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: DataTable(
                  columns: [
                    for (final label in [
                      t('المبلغ', 'Amount'),
                      t('المتبقي', 'Remaining'),
                      t('الحالة', 'Status'),
                    ])
                      DataColumn(label: Text(label)),
                  ],
                  rows: [
                    for (final row in rows)
                      DataRow(
                        cells: [
                          DataCell(
                            Text(
                              '${row.amount.displayTwoDecimals()} ${row.currency}',
                            ),
                          ),
                          DataCell(
                            Text(
                              '${row.remaining.displayTwoDecimals()} ${row.currency}',
                            ),
                          ),
                          DataCell(Text(_statusLabel(row.status, t))),
                        ],
                      ),
                  ],
                ),
              ),
          ],
        ),
      );
    },
  );
}

/// A bare array body, which every list endpoint here answers with.
List<Map<String, Object?>>? _rows(Object? json) {
  if (json is! List) return null;
  return [
    for (final item in json)
      if (item is Map<String, Object?>) item,
  ];
}

/// The three decisions a request can carry, in the words the web's finance
/// filters use. An unknown code is printed as the server sent it.
String _statusLabel(String status, String Function(String, String) t) =>
    switch (status) {
      'pending' => t('قيد الانتظار', 'Pending'),
      'approved' => t('معتمد', 'Approved'),
      'rejected' => t('مرفوض', 'Rejected'),
      _ => status,
    };

class _PayFigure extends StatelessWidget {
  const _PayFigure({required this.label, required this.value});
  final String label, value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: theme.textTheme.labelSmall),
        const SizedBox(height: DesktopTokens.space4),
        Text(value, style: theme.textTheme.titleMedium),
      ],
    );
  }
}
