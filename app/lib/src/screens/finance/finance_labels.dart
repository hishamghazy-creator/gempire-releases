// Keep Material aligned with the application dependency.
// ignore_for_file: deprecated_member_use

/// The words the server's own status and bucket codes stand for.
///
/// The API sends codes (`overdue`, `partially_paid`, `draft`, `Current`,
/// `1-30 Days`), not sentences, and a code is not a word in either language.
/// Every label here is a string the web's own Arabic table carries — checked
/// against the live build 1.3.148 — so the desktop says what the web says.
/// A code with no entry is printed exactly as the server sent it: a code
/// nobody translated is better than a word somebody invented.
library;

/// `GET /financial-reports/aging` buckets, by the key the server sends.
///
/// The web's own aging table on /finance/reports prints these five in Arabic;
/// its standalone aging page prints the server's English key, which is a
/// difference in the web, not a translation to copy.
String agingBucketLabel(
  String bucket,
  String Function(String ar, String en) t,
) => switch (bucket) {
  'Current' => t('حالية', 'Current'),
  '1-30 Days' => t('1-30 يومًا', '1-30 Days'),
  '31-60 Days' => t('31-60 يومًا', '31-60 Days'),
  '61-90 Days' => t('61-90 يومًا', '61-90 Days'),
  '90+ Days' => t('أكثر من 90 يومًا', '90+ Days'),
  _ => bucket,
};

/// An invoice's `display_status` on the receivables report.
String invoiceStatusLabel(
  String status,
  String Function(String ar, String en) t,
) => switch (status) {
  'draft' => t('مسودة', 'Draft'),
  'issued' => t('صادرة', 'Issued'),
  'partially_paid' => t('مدفوعة جزئيًا', 'Partially paid'),
  'paid' => t('مدفوعة', 'Paid'),
  'overdue' => t('متأخرة', 'Overdue'),
  'cancelled' => t('ملغاة', 'Cancelled'),
  'void' => t('مُلغاة', 'Void'),
  _ => status,
};

/// A bonus, deduction or expense decision.
String requestStatusLabel(
  String status,
  String Function(String ar, String en) t,
) => switch (status) {
  'pending' => t('قيد الانتظار', 'Pending'),
  'approved' => t('معتمد', 'Approved'),
  'rejected' => t('مرفوض', 'Rejected'),
  _ => status,
};

/// A payroll period: draft -> reviewed -> approved -> paid.
String periodStatusLabel(
  String status,
  String Function(String ar, String en) t,
) => switch (status) {
  'draft' => t('مسودة', 'Draft'),
  'reviewed' => t('تمت المراجعة', 'Reviewed'),
  'approved' => t('معتمد', 'Approved'),
  'paid' => t('مدفوعة', 'Paid'),
  _ => status,
};

/// The company's own currency, for the aggregate figures only.
///
/// The report endpoints send plain decimals with no currency at all, and the
/// web prints ج.م after every one of them as a client-side default. Those
/// figures are company-wide aggregates in the base currency, so the desktop
/// prints the same suffix.
///
/// This is deliberately NOT used for a per-record amount: an invoice, a
/// payment, an expense, a bonus or a salary carries its own currency from the
/// server, and that amount prints the currency it carries — never this
/// default. A record that could be in USD must never be labelled EGP.
const companyCurrencyAr = 'ج.م';
const companyCurrencyEn = 'EGP';

/// An aggregate report figure with the company currency after it.
String aggregateMoney(String shown, {required bool arabic}) =>
    '$shown ${arabic ? companyCurrencyAr : companyCurrencyEn}';
