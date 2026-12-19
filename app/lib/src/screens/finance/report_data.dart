import 'finance_snapshot.dart';
import 'server_amount.dart';

/// The financial reports have different shapes, and current server totals
/// are not grouped by currency. Display a currency only when the object
/// carrying that value also supplies a valid currency code. A missing label
/// does not make a mixed-currency sum correct.
class ReportAmount {
  ReportAmount.fromJson(Map<String, Object?> json, String field)
    : amount = _read(json, field),
      currency = _currency(json['currency']);
  final ServerAmount amount;
  final String? currency;

  String display() {
    final value = amount.displayTwoDecimals();
    return currency == null ? value : '$value $currency';
  }

  static String? _currency(Object? value) =>
      value is String &&
          value.length == 3 &&
          RegExp(r'^[A-Z]{3}$').hasMatch(value)
      ? value
      : null;
  static ServerAmount _read(Map<String, Object?> json, String key) {
    final value = ServerAmount.read(financeValue<String>(json, key));
    if (value == null) throw FormatException('Invalid $key');
    return value;
  }
}

class RevenueReportData {
  RevenueReportData.fromJson(Map<String, Object?> json)
    : issued = ReportAmount.fromJson(json, 'total_issued'),
      collected = ReportAmount.fromJson(json, 'total_collected'),
      invoiceCount = financeValue<int>(json, 'invoice_count');
  final ReportAmount issued, collected;
  final int invoiceCount;
}

class ReceivablesReportData {
  ReceivablesReportData.fromJson(Map<String, Object?> json)
    : outstanding = ReportAmount.fromJson(json, 'total_outstanding'),
      items = financeRows(
        json['items'],
      ).map(ReceivableReportItem.fromJson).toList(growable: false);
  final ReportAmount outstanding;
  final List<ReceivableReportItem> items;
}

class ReceivableReportItem {
  ReceivableReportItem.fromJson(Map<String, Object?> json)
    : id = financeValue<int>(json, 'invoice_id'),
      number = json['invoice_number'] == null
          ? null
          : financeValue<String>(json, 'invoice_number'),
      due = json['due_date'] == null
          ? null
          : financeValue<String>(json, 'due_date'),
      status = financeValue<String>(json, 'display_status'),
      outstanding = ReportAmount.fromJson(json, 'outstanding_balance');
  final int id;
  final String? number, due;
  final String status;
  final ReportAmount outstanding;
}

class AgingReportData {
  AgingReportData.fromJson(Map<String, Object?> json)
    : asOf = financeValue<String>(json, 'as_of'),
      buckets = financeRows(
        json['buckets'],
      ).map(AgingReportBucket.fromJson).toList(growable: false);
  final String asOf;
  final List<AgingReportBucket> buckets;
}

class AgingReportBucket {
  AgingReportBucket.fromJson(Map<String, Object?> json)
    : name = financeValue<String>(json, 'bucket'),
      outstanding = ReportAmount.fromJson(json, 'outstanding_balance'),
      invoiceCount = financeValue<int>(json, 'invoice_count');
  final String name;
  final ReportAmount outstanding;
  final int invoiceCount;
}

/// `GET /financial-reports/expenses` -> `{items: [{category,
/// total_approved, total_pending}]}`.
///
/// The report groups the `expense` table by category and sums approved and
/// pending separately; neither total carries a currency of its own, so the
/// figure is printed the way the server spells it and no currency is invented.
class ExpensesReportData {
  ExpensesReportData.fromJson(Map<String, Object?> json)
    : items = financeRows(
        json['items'],
      ).map(ExpenseCategoryRow.fromJson).toList(growable: false);
  final List<ExpenseCategoryRow> items;
}

class ExpenseCategoryRow {
  ExpenseCategoryRow.fromJson(Map<String, Object?> json)
    : category = financeValue<String>(json, 'category'),
      approved = _sum(json, 'total_approved'),
      pending = _sum(json, 'total_pending');
  final String category;
  final ServerAmount approved, pending;

  static ServerAmount _sum(Map<String, Object?> json, String key) {
    final value = ServerAmount.read(json[key]);
    if (value == null) throw FormatException('Invalid $key');
    return value;
  }
}

/// `GET /financial-reports/project-financials/{project_id}` ->
/// `{project_id, revenue, applicable_expenses, applicable_adjustments,
/// project_financial_result}`. The result is the server's own subtraction;
/// this type never recomputes it.
class ProjectFinancialsData {
  ProjectFinancialsData.fromJson(Map<String, Object?> json)
    : projectId = financeValue<int>(json, 'project_id'),
      revenue = _figure(json, 'revenue'),
      expenses = _figure(json, 'applicable_expenses'),
      adjustments = _figure(json, 'applicable_adjustments'),
      result = _figure(json, 'project_financial_result');
  final int projectId;
  final ServerAmount revenue, expenses, adjustments, result;

  static ServerAmount _figure(Map<String, Object?> json, String key) {
    final value = ServerAmount.read(json[key]);
    if (value == null) throw FormatException('Invalid $key');
    return value;
  }
}
