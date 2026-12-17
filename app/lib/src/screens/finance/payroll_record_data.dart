import 'finance_snapshot.dart';
import 'server_amount.dart';

/// Source: the server PayrollRecordOut response model, not populated live rows.
class PayrollRecordData {
  PayrollRecordData.fromJson(Map<String, Object?> json)
    : employeeId = financeValue<int>(json, 'employee_user_id'),
      currency = financeValue<String>(json, 'currency'),
      status = financeValue<String>(json, 'status'),
      baseSalary = _amount(json, 'base_salary_snapshot'),
      allowances = _amount(json, 'allowances_snapshot'),
      additionsSnapshot = _amount(json, 'additions_snapshot'),
      deductionsSnapshot = _amount(json, 'deductions_snapshot'),
      bonusTotal = _amount(json, 'bonuses_total'),
      deductionTotal = _amount(json, 'deductions_total'),
      advancesDeducted = _amount(json, 'advances_deducted'),
      netAmount = _amount(json, 'net_amount');

  final int employeeId;
  final String currency, status;
  final ServerAmount baseSalary, allowances, advancesDeducted, netAmount;

  // These are four distinct server figures, not two pairs of aliases.
  // Do not merge them or use one to fill in another.
  final ServerAmount additionsSnapshot,
      deductionsSnapshot,
      bonusTotal,
      deductionTotal;

  static ServerAmount _amount(Map<String, Object?> json, String key) {
    final amount = ServerAmount.read(financeValue<String>(json, key));
    if (amount == null) throw FormatException('Invalid $key');
    return amount;
  }
}
