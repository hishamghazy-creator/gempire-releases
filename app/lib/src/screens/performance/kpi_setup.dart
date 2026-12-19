// Keep Material aligned with the application dependency.
// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import '../../design/desktop_tokens.dart';
import '../finance/finance_widgets.dart';

/// One row of `GET /kpi/metrics` — the configured KPI list the server keeps in
/// `kpi_metric`.
///
/// Field names are that response model's own: `{metric_id, code, label,
/// description, kind, computed_key, unit, higher_is_better, enabled,
/// sort_order}`. A computed KPI carries a `computed_key` (assigned, approved,
/// on_time, late_open, revisions, avg_score, on_time_pct, avg_delay_days,
/// active); a manual one is entered by management through `POST /kpi/values`.
class KpiMetric {
  const KpiMetric({
    required this.id,
    required this.code,
    required this.label,
    this.unit,
    required this.kind,
    required this.enabled,
    required this.sortOrder,
  });

  factory KpiMetric.fromJson(Map<String, Object?> json) => KpiMetric(
    id: json['metric_id'] is int ? json['metric_id']! as int : 0,
    code: json['code'] is String ? json['code']! as String : '',
    label: json['label'] is String ? json['label']! as String : '',
    unit: json['unit'] is String && (json['unit']! as String).isNotEmpty
        ? json['unit']! as String
        : null,
    kind: json['kind'] is String ? json['kind']! as String : '',
    enabled: json['enabled'] == true,
    sortOrder: json['sort_order'] is int ? json['sort_order']! as int : 0,
  );

  final int id;
  final String code;
  final String label;
  final String? unit;
  final String kind;
  final bool enabled;
  final int sortOrder;

  /// What the card's chip says: the server calculates this one, nobody types
  /// it in.
  bool get isCalculated => kind == 'computed';
}

/// The `code` a new KPI is filed under.
///
/// `POST /kpi/metrics` requires `^[a-z][a-z0-9_]{1,39}$`, and the web's own
/// form asks only for a name and an optional unit — so the code is derived
/// here. A Latin name becomes its own slug; anything else (an Arabic name, a
/// name of one character, a name that starts with a digit) cannot be spelled
/// in that alphabet, so it is filed under `kpi_<seed>`, which is unique by
/// construction and never collides with a slug someone else typed.
String kpiCodeFor(String label, {required int seed}) {
  final slug = label
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
      .replaceAll(RegExp(r'^_+|_+$'), '');
  final candidate = slug.length > 40 ? slug.substring(0, 40) : slug;
  if (RegExp(r'^[a-z][a-z0-9_]{1,39}$').hasMatch(candidate)) return candidate;
  return 'kpi_$seed';
}

/// The KPI setup block on the Team KPIs page: one card per configured KPI,
/// each with its calculated/entered chip, whether it is shown, and the button
/// that hides it — plus the form that adds a new one.
///
/// The web's own words, from its `/kpi` screen: the section is «إعداد
/// المؤشرات», the sentence under it «ضيف مؤشر جديد في أي وقت. اخفي المؤشر بدل
/// ما تمسحه.», the chip «بيتحسب تلقائي», the state «ظاهر», the buttons «اخفي»
/// and «ضيف مؤشر», and the two fields «اسم المؤشر الجديد» and «الوحدة
/// (اختياري)».
class KpiSetupBlock extends StatefulWidget {
  const KpiSetupBlock({
    super.key,
    required this.metrics,
    required this.onToggle,
    required this.onAdd,
    this.busyId,
    this.adding = false,
    this.invalid = false,
    this.failed = false,
  });

  final List<KpiMetric> metrics;

  /// Hides or shows one KPI. The server keeps the row either way: a hidden KPI
  /// stops appearing as a column, it is never deleted.
  final void Function(KpiMetric metric, bool enabled) onToggle;

  /// Adds a manual KPI. The label is trimmed and never empty; the unit is
  /// optional.
  final void Function(String label, String? unit) onAdd;

  final int? busyId;
  final bool adding;
  final bool invalid;
  final bool failed;

  @override
  State<KpiSetupBlock> createState() => _KpiSetupBlockState();
}

class _KpiSetupBlockState extends State<KpiSetupBlock> {
  final _name = TextEditingController();
  final _unit = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    _unit.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    String t(String ar, String en) => rtl ? ar : en;
    final theme = Theme.of(context);
    return FinanceSurface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FinanceEyebrow(t('إعداد المؤشرات', 'KPI setup')),
          const SizedBox(height: DesktopTokens.space8),
          Text(
            t(
              'ضيف مؤشر جديد في أي وقت. اخفي المؤشر بدل ما تمسحه.',
              'Add a new KPI any time. Hide a KPI instead of deleting it.',
            ),
            style: theme.textTheme.bodyMedium?.copyWith(
              color: DesktopTokens.meta,
            ),
          ),
          const SizedBox(height: DesktopTokens.space24),
          _grid(t),
          const SizedBox(height: DesktopTokens.space32),
          const Divider(height: 1, color: DesktopTokens.hairline),
          const SizedBox(height: DesktopTokens.space24),
          FinanceFormGrid(
            fields: [
              FinanceField(
                label: t('اسم المؤشر الجديد', 'New KPI name'),
                controller: _name,
              ),
              FinanceField(
                label: t('الوحدة (اختياري)', 'Unit (optional)'),
                controller: _unit,
              ),
            ],
          ),
          const SizedBox(height: DesktopTokens.space20),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: FinanceButton(
              label: widget.adding
                  ? t('جارٍ الإضافة...', 'Adding...')
                  : t('ضيف مؤشر', 'Add KPI'),
              onPressed: widget.adding
                  ? null
                  : () {
                      final label = _name.text.trim();
                      final unit = _unit.text.trim();
                      widget.onAdd(label, unit.isEmpty ? null : unit);
                      if (label.isNotEmpty) _name.clear();
                      _unit.clear();
                    },
            ),
          ),
          if (widget.invalid)
            Padding(
              padding: const EdgeInsets.only(top: DesktopTokens.space12),
              child: Text(
                t('اكتب اسم المؤشر الأول.', 'Enter the KPI name first.'),
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: DesktopTokens.danger,
                ),
              ),
            ),
          if (widget.failed)
            Padding(
              padding: const EdgeInsets.only(top: DesktopTokens.space12),
              child: Text(
                t(
                  'تعذّر حفظ المؤشر.',
                  'Could not save the KPI.',
                ),
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: DesktopTokens.danger,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _grid(String Function(String, String) t) => LayoutBuilder(
    builder: (context, box) {
      final columns = box.maxWidth >= 960
          ? 3
          : box.maxWidth >= 620
          ? 2
          : 1;
      const gap = DesktopTokens.space16;
      final width = (box.maxWidth - gap * (columns - 1)) / columns;
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [
          for (final metric in widget.metrics)
            SizedBox(width: width, child: _card(context, metric, t)),
        ],
      );
    },
  );

  Widget _card(
    BuildContext context,
    KpiMetric metric,
    String Function(String, String) t,
  ) {
    final theme = Theme.of(context);
    final busy = widget.busyId == metric.id;
    return Container(
      key: ValueKey('kpi-setup-card-${metric.code}'),
      padding: const EdgeInsets.all(DesktopTokens.space20),
      decoration: BoxDecoration(
        color: DesktopTokens.raised,
        borderRadius: BorderRadius.circular(DesktopTokens.radiusSmall),
        border: Border.all(color: DesktopTokens.hairline),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(metric.label, style: theme.textTheme.titleMedium),
                const SizedBox(height: DesktopTokens.space8),
                Wrap(
                  spacing: DesktopTokens.space8,
                  runSpacing: DesktopTokens.space4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (metric.isCalculated)
                      FinanceCountChip(t('بيتحسب تلقائي', 'CALCULATED')),
                    Text(
                      metric.enabled
                          ? t('ظاهر', 'Shown')
                          : t('مخفي', 'Hidden'),
                      style: theme.textTheme.labelSmall,
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: DesktopTokens.space16),
          FinanceButton(
            label: metric.enabled ? t('اخفي', 'Hide') : t('إظهار', 'Show'),
            onPressed: busy || widget.busyId != null
                ? null
                : () => widget.onToggle(metric, !metric.enabled),
          ),
        ],
      ),
    );
  }
}
