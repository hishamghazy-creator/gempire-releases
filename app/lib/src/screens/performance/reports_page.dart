// Keep Material aligned with the application dependency.
// ignore_for_file: deprecated_member_use

import '../offline/offline_notice.dart';
import 'package:flutter/material.dart';
import 'package:gempire_sync/gempire_sync.dart';

import '../../page_api.dart';
import '../finance/finance_reader.dart';
import '../finance/finance_widgets.dart';
import 'performance_data.dart';

/// Blank while the amber strip is already saying there is no connection.
String offlineText(BuildContext context, String text) =>
    OfflineScope.isOffline(context) ? '' : text;

/// Body for `/reports` — the web's Reports screen.
///
/// The web draws two sections on this route: the generated reports
/// (`GET /reports`), and the KPI definitions (`GET /kpis`). It shows the
/// definitions only, because the definition table carries no current-value
/// column, and says so rather than inventing a figure.
class ReportsPage extends StatefulWidget {
  const ReportsPage({super.key, required this.api, this.onUnauthorized});

  final PageApi api;
  final VoidCallback? onUnauthorized;

  @override
  State<ReportsPage> createState() => _ReportsPageState();
}

class _ReportsPageState extends State<ReportsPage> {
  final _reports = FinanceReader<(ApiResult, List<ReportEntry>?, int?)>();
  final _definitions =
      FinanceReader<(ApiResult, List<KpiDefinitionRow>?, int?)>();
  String _typeFilter = '';

  @override
  void initState() {
    super.initState();
    _read();
  }

  @override
  void didUpdateWidget(covariant ReportsPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.api, widget.api)) _read();
  }

  @override
  void dispose() {
    _reports.dispose();
    _definitions.dispose();
    super.dispose();
  }

  Future<void> _read() async {
    final api = widget.api;
    await _reports.load(() async {
      final result = await api.get(
        '/reports',
        query: const {'page_size': '200'},
      );
      final items = result.ok ? envelopeItems(result.json) : null;
      return (
        result,
        items == null
            ? null
            : [for (final row in items) ReportEntry.fromJson(row)],
        result.ok ? envelopeTotal(result.json) : null,
      );
    });
    await _definitions.load(() async {
      final result = await api.get('/kpis', query: const {'page_size': '100'});
      final items = result.ok ? envelopeItems(result.json) : null;
      return (
        result,
        items == null
            ? null
            : [for (final row in items) KpiDefinitionRow.fromJson(row)],
        result.ok ? envelopeTotal(result.json) : null,
      );
    });
    if (mounted &&
        identical(api, widget.api) &&
        (_reports.value?.$1.kind == ApiResultKind.unauthorized ||
            _definitions.value?.$1.kind == ApiResultKind.unauthorized)) {
      widget.onUnauthorized?.call();
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([_reports, _definitions]),
    builder: (context, _) {
      final arabic = Directionality.of(context) == TextDirection.rtl;
      String t(String ar, String en) => arabic ? ar : en;
      final answer = _reports.value?.$1;
      if (answer?.kind == ApiResultKind.locked ||
          answer?.kind == ApiResultKind.unauthorized) {
        return const SizedBox.shrink();
      }
      final loading =
          _reports.status == FinanceReadStatus.loading ||
          _definitions.status == FinanceReadStatus.loading;

      return FinancePageBody(
        eyebrow: t('التقارير', 'Reports'),
        title: t('التقارير', 'Reports'),
        description: t(
          'تقارير مُنشأة، محددة النطاق حسب العميل أو المستلم أو على مستوى المؤسسة بأكملها.',
          'Generated reports, scoped by client, recipient, or organization-wide.',
        ),
        refreshLabel: loading
            ? t('جارٍ التحديث...', 'Refreshing...')
            : t('تحديث', 'Refresh'),
        onRefresh: loading ? null : _read,
        children: [
          _reportsSection(t, arabic, loading),
          const SizedBox(height: 24),
          _definitionsSection(t, arabic, loading),
        ],
      );
    },
  );

  Widget _reportsSection(
    String Function(String, String) t,
    bool arabic,
    bool loading,
  ) {
    final all = _reports.value?.$2;
    final needle = _typeFilter.toLowerCase();
    final rows = all == null || needle.isEmpty
        ? all
        : [
            for (final row in all)
              // The user sees a label and types what they see, so the filter
              // reads the identifier and both labels. An unknown type still
              // matches on its identifier, so it can never filter itself out.
              if (row.type.toLowerCase().contains(needle) ||
                  _typeLabel(row.type, true).toLowerCase().contains(needle) ||
                  _typeLabel(row.type, false).toLowerCase().contains(needle))
                row,
          ];
    final total = _reports.value?.$3;
    return FinancePanel(
      eyebrow: t('فهرس التقارير', 'Report catalog'),
      title: t('التقارير المُنشأة', 'Generated reports'),
      trailing: total == null
          ? null
          : FinanceCountChip(
              // The web's own plural: zero is "0 تقارير", not "0 تقرير".
              arabic
                  ? switch (total) {
                      1 => 'تقرير واحد',
                      2 => 'تقريرين',
                      >= 3 && <= 10 => '$total تقارير',
                      0 => '0 تقارير',
                      _ => '$total تقرير',
                    }
                  : total == 1
                  ? '1 report'
                  : '$total reports',
            ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // The web draws this filter inside the card, above the table.
          _TypeFilter(
            hint: t('التصفية حسب نوع التقرير...', 'Filter by report type...'),
            onChanged: (value) => setState(() => _typeFilter = value.trim()),
          ),
          const SizedBox(height: 16),
          if (loading)
            Center(
              child: Text(t('جارٍ تحميل التقارير...', 'Loading reports...')),
            )
          else if (rows == null)
            Center(
              child: Text(
                offlineText(context, t('تعذّر تحميل التقارير.', 'Could not load the reports.')),
              ),
            )
          else if (rows.isEmpty)
            FinanceEmptyState(
              eyebrow: t(
                'لا توجد تقارير مطابقة لهذا الفلتر',
                'No reports match this filter',
              ),
              title: t(
                'لم يتم إنشاء أي تقارير بعد، أو لا يوجد منها ما هو مرئي لدورك.',
                'No reports have been generated yet, or none are visible to your role.',
              ),
              description: '',
            )
          else
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                columns: [
                  // Four columns, as the web draws them: the period is one
                  // range cell rather than a From and a To, and the third
                  // column is the scope rather than the recipient
                  // (performance parity, 19 December 2026).
                  for (final name in [
                    t('النوع', 'Type'),
                    t('الفترة', 'Period'),
                    t('النطاق', 'Scope'),
                    t('تم الإنشاء', 'Generated at'),
                  ])
                    DataColumn(label: Text(name)),
                ],
                rows: [
                  for (final row in rows)
                    DataRow(
                      cells: [
                        DataCell(Text(_typeLabel(row.type, arabic))),
                        DataCell(
                          Text(
                            '${_date(row.periodStart, arabic)} – '
                            '${_date(row.periodEnd, arabic)}',
                          ),
                        ),
                        DataCell(Text(_scope(row, t, arabic))),
                        DataCell(Text(_moment(row.generatedAt, arabic))),
                      ],
                    ),
                ],
              ),
            ),
          // The server reports a total that can be larger than the page it
          // returns. Say so instead of letting a capped page look complete.
          if (!loading && all != null && total != null && total > all.length)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(
                t(
                  'عرض ${all.length} من $total',
                  'Showing ${all.length} of $total',
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _definitionsSection(
    String Function(String, String) t,
    bool arabic,
    bool loading,
  ) {
    final rows = _definitions.value?.$2;
    final total = _definitions.value?.$3;
    return FinancePanel(
      // The web's eyebrow over this panel is the full name of the area.
      eyebrow: t('مؤشرات الأداء الرئيسية', 'KPIs'),
      title: t('تعريفات مؤشرات الأداء', 'KPI definitions'),
      trailing: total == null
          ? null
          : FinanceCountChip(
              // Zero is "0 تعريفات" on the web, not "0 تعريف".
              arabic
                  ? switch (total) {
                      1 => 'تعريف واحد',
                      2 => 'تعريفين',
                      >= 3 && <= 10 => '$total تعريفات',
                      0 => '0 تعريفات',
                      _ => '$total تعريف',
                    }
                  : total == 1
                  ? '1 definition'
                  : '$total definitions',
            ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            t(
              'التعريفات بس، مفيش قيم حالية بعد.',
              'Definitions only -- this schema has no live current-value column, so no numeric figure is shown or invented.',
            ),
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 20),
          if (loading)
            Center(
              child: Text(
                t(
                  'جارٍ تحميل تعريفات مؤشرات الأداء الرئيسية...',
                  'Loading KPI definitions...',
                ),
              ),
            )
          else if (rows == null)
            Center(
              child: Text(
                t(
                  offlineText(context, 'تعذّر تحميل تعريفات مؤشرات الأداء.'),
                  'Could not load the KPI definitions.',
                ),
              ),
            )
          else if (rows.isEmpty)
            // No eyebrow over this one on the web: the panel's own eyebrow and
            // title are already the heading, and a second line above the empty
            // title was the desktop's addition.
            FinanceEmptyState(
              title: t(
                'لم تُهيَّأ تعريفات مؤشرات أداء رئيسية بعد',
                'No KPI definitions configured yet',
              ),
              description: '',
            )
          else
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                columns: [
                  for (final name in [
                    t('مؤشر أداء رئيسي', 'KPI'),
                    t('الفئة', 'Category'),
                    t('الدور المعمول به', 'Applicable role'),
                    t('التعريف', 'Definition'),
                  ])
                    DataColumn(label: Text(name)),
                ],
                rows: [
                  for (final row in rows)
                    DataRow(
                      cells: [
                        DataCell(Text(row.name)),
                        DataCell(
                          Text(row.category.isEmpty ? '-' : row.category),
                        ),
                        DataCell(Text(_role(row.applicableRoleId, t))),
                        DataCell(
                          SizedBox(
                            width: 380,
                            child: Text(row.definition, maxLines: 2),
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  /// The server sends a role id, not a role name, on this endpoint. The web
  /// prints the id alone; this does the same and never glues a number to a
  /// word. No role set means the KPI applies to everyone.
  String _role(int? id, String Function(String, String) t) =>
      id == null ? t('كل الأدوار', 'All roles') : '\u2066$id\u2069';

  /// The scope in words, with a Latin digit: العميل 7، الموظف 12، كل المؤسسة
  /// on the Arabic side and Client 7 / Employee 12 / Org-wide in English.
  /// The payload carries the ids only - the names need a join the server does
  /// not do yet (reporting.py joins the client row already; the employee name
  /// would come off a join on recipient_user_id).
  String _scope(ReportEntry row, String Function(String, String) t, bool ar) {
    String id(int value) => '\u2066$value\u2069';
    if (row.recipientClientId case final value?) {
      return ar ? 'العميل ${id(value)}' : 'Client ${id(value)}';
    }
    if (row.recipientUserId case final value?) {
      return ar ? 'الموظف ${id(value)}' : 'Employee ${id(value)}';
    }
    return ar ? 'كل المؤسسة' : 'Org-wide';
  }

  /// The report type in words. The server sends an identifier and the web has
  /// no rows to copy a label from, so this map is the desktop's own until the
  /// server carries the label; an unknown type falls back to the identifier
  /// with its underscores opened up rather than to a guessed sentence.
  String _typeLabel(String type, bool arabic) {
    if (type.isEmpty) return '-';
    const labels = <String, (String, String)>{
      'monthly_operations': ('العمليات الشهرية', 'Monthly operations'),
      'client_performance': ('أداء العميل', 'Client performance'),
      'payroll_summary': ('ملخص الرواتب', 'Payroll summary'),
      'sla_compliance': ('الالتزام بـ SLA', 'SLA compliance'),
      'revenue': ('الإيرادات', 'Revenue'),
    };
    final label = labels[type];
    if (label != null) return arabic ? label.$1 : label.$2;
    return type.replaceAll('_', ' ');
  }

  static const _monthsAr = [
    'يناير',
    'فبراير',
    'مارس',
    'أبريل',
    'مايو',
    'يونيو',
    'يوليو',
    'أغسطس',
    'سبتمبر',
    'أكتوبر',
    'نوفمبر',
    'ديسمبر',
  ];
  static const _monthsEn = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];

  /// `2026-11-01` -> `1 نوفمبر 2026`. The program writes dates in words
  /// everywhere else, and this table was the only place printing ISO.
  String _date(String? value, bool arabic) {
    if (value == null) return '-';
    final parts = value.split('-');
    if (parts.length != 3) return '\u2066$value\u2069';
    final year = int.tryParse(parts[0]);
    final month = int.tryParse(parts[1]);
    final day = int.tryParse(parts[2]);
    if (year == null || month == null || day == null) {
      return '\u2066$value\u2069';
    }
    if (month < 1 || month > 12) return '\u2066$value\u2069';
    final name = arabic ? _monthsAr[month - 1] : _monthsEn[month - 1];
    // The day is isolated so an Arabic line keeps it first (rightmost) instead
    // of pushing the numeral to the far end of the phrase.
    return arabic ? '\u2066$day\u2069 $name $year' : '$day $name $year';
  }

  /// `2026-12-01T06:12:00` -> `1 ديسمبر 2026، 6:12 ص`. The server's value is
  /// shown as sent; this page does not re-time it, only writes it the way the
  /// rest of the program writes a moment.
  String _moment(String? value, bool arabic) {
    if (value == null) return '-';
    final cut = value.indexOf('T');
    if (cut < 0) return _date(value, arabic);
    final date = _date(value.substring(0, cut), arabic);
    final rest = value.substring(cut + 1);
    final pieces = rest.split(':');
    final hour24 = int.tryParse(pieces.first);
    final minute = pieces.length > 1 ? pieces[1] : '00';
    if (hour24 == null) return date;
    final afternoon = hour24 >= 12;
    final hour12 = hour24 % 12 == 0 ? 12 : hour24 % 12;
    final suffix = arabic ? (afternoon ? 'م' : 'ص') : (afternoon ? 'PM' : 'AM');
    final time = '\u2066$hour12:$minute $suffix\u2069';
    return '$date${arabic ? '،' : ','} $time';
  }
}

/// The bordered filter box the web draws above the report table.
class _TypeFilter extends StatefulWidget {
  const _TypeFilter({required this.hint, required this.onChanged});
  final String hint;
  final ValueChanged<String> onChanged;

  @override
  State<_TypeFilter> createState() => _TypeFilterState();
}

class _TypeFilterState extends State<_TypeFilter> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final outline = OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: const BorderSide(color: Color(0xFF737784)),
    );
    return SizedBox(
      height: 49,
      child: TextField(
        controller: _controller,
        onChanged: widget.onChanged,
        textAlign: TextAlign.start,
        style: Theme.of(context).textTheme.bodyMedium,
        decoration: InputDecoration(
          filled: true,
          fillColor: const Color(0xFF050506),
          hintText: widget.hint,
          contentPadding: const EdgeInsets.symmetric(horizontal: 12),
          border: outline,
          enabledBorder: outline,
          focusedBorder: outline.copyWith(
            borderSide: BorderSide(color: colors.primary),
          ),
        ),
      ),
    );
  }
}
