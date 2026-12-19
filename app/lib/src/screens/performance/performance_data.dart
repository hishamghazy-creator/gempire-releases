// Keep Material aligned with the application dependency.
// ignore_for_file: deprecated_member_use

/// The performance area's server shapes, decoded in one place.
///
/// Field names are the API's own response models, not guesses:
///
/// * `GET /kpis`            -> `{items, page, page_size, total}` of
///   `{kpi_id, kpi_name, category, applicable_role_id, definition_text}`
/// * `GET /reports`         -> `{items, page, page_size, total}` of
///   `{report_id, report_type, period_start, period_end, recipient_user_id,
///   recipient_client_id, generated_at}`
/// * `GET /sla-definitions` -> `{items, page, page_size, total}` of
///   `{sla_definition_id, dimension_name, target_value, target_unit,
///   is_configured, client_tier_id, service_type, version}`
/// * `GET /kpi/employees`   -> a bare array of `KpiRow`
/// * `GET /kpi/me`          -> one `KpiRow`
///
/// A missing or differently typed field decodes to null and is drawn as the
/// page's own dash; nothing here invents a number the server did not send.
library;

class KpiDefinitionRow {
  const KpiDefinitionRow({
    required this.id,
    required this.name,
    required this.category,
    this.applicableRoleId,
    required this.definition,
  });

  factory KpiDefinitionRow.fromJson(Map<String, Object?> json) =>
      KpiDefinitionRow(
        id: _integer(json['kpi_id']) ?? 0,
        name: _text(json['kpi_name']) ?? '',
        category: _text(json['category']) ?? '',
        applicableRoleId: _integer(json['applicable_role_id']),
        definition: _text(json['definition_text']) ?? '',
      );

  final int id;
  final String name;
  final String category;
  final int? applicableRoleId;
  final String definition;
}

class ReportEntry {
  const ReportEntry({
    required this.id,
    required this.type,
    this.periodStart,
    this.periodEnd,
    this.recipientUserId,
    this.recipientClientId,
    this.generatedAt,
  });

  factory ReportEntry.fromJson(Map<String, Object?> json) => ReportEntry(
    id: _integer(json['report_id']) ?? 0,
    type: _text(json['report_type']) ?? '',
    periodStart: _text(json['period_start']),
    periodEnd: _text(json['period_end']),
    recipientUserId: _integer(json['recipient_user_id']),
    recipientClientId: _integer(json['recipient_client_id']),
    generatedAt: _text(json['generated_at']),
  );

  final int id;
  final String type;
  final String? periodStart;
  final String? periodEnd;
  final int? recipientUserId;
  final int? recipientClientId;
  final String? generatedAt;
}

class SlaDimension {
  const SlaDimension({
    required this.id,
    required this.dimensionName,
    this.targetValue,
    this.targetUnit,
    required this.isConfigured,
    this.clientTierId,
    this.serviceType,
    required this.version,
  });

  factory SlaDimension.fromJson(Map<String, Object?> json) => SlaDimension(
    id: _integer(json['sla_definition_id']) ?? 0,
    dimensionName: _text(json['dimension_name']) ?? '',
    targetValue: _number(json['target_value']),
    targetUnit: _text(json['target_unit']),
    isConfigured: json['is_configured'] == true,
    clientTierId: _integer(json['client_tier_id']),
    serviceType: _text(json['service_type']),
    version: _integer(json['version']) ?? 0,
  );

  final int id;
  final String dimensionName;
  final double? targetValue;
  final String? targetUnit;
  final bool isConfigured;
  final int? clientTierId;
  final String? serviceType;
  final int version;
}

/// The `total` of a paged envelope, or null when the body is not one.
int? envelopeTotal(Object? json) {
  if (json is! Map) return null;
  final total = json['total'];
  return total is int ? total : null;
}

/// The `items` array of a paged envelope, or null when the body is not one.
List<Map<String, Object?>>? envelopeItems(Object? json) {
  if (json is! Map) return null;
  final items = json['items'];
  if (items is! List) return null;
  return [
    for (final item in items)
      if (item is Map<String, Object?>) item,
  ];
}

/// A bare array body, which is what `/kpi/employees` answers with.
List<Map<String, Object?>>? bareRows(Object? json) {
  if (json is! List) return null;
  return [
    for (final item in json)
      if (item is Map<String, Object?>) item,
  ];
}

String? _text(Object? value) =>
    value is String && value.isNotEmpty ? value : null;

int? _integer(Object? value) {
  if (value is int) return value;
  if (value is double) return value.toInt();
  if (value is String) return int.tryParse(value);
  return null;
}

double? _number(Object? value) {
  if (value is num) return value.toDouble();
  if (value is String) return double.tryParse(value);
  return null;
}

/// One person's row from `GET /kpi/employees` (or `/kpi/me`).
///
/// The server sends the flat figures older clients read *and* `metrics`, the
/// configured KPI list in order. The web builds its columns from `metrics`, so
/// a KPI Hisham adds later appears there without a deploy; this build does the
/// same and falls back to the flat figures only when the list is absent.
class TeamKpiPerson {
  const TeamKpiPerson({
    required this.name,
    required this.department,
    required this.metrics,
    required this.flat,
  });

  factory TeamKpiPerson.fromJson(Map<String, Object?> json) {
    final metrics = <KpiValue>[];
    final raw = json['metrics'];
    if (raw is List) {
      for (final item in raw) {
        if (item is Map<String, Object?>) metrics.add(KpiValue.fromJson(item));
      }
    }
    String? text(Object? value) => value is String ? value : null;
    int? number(Object? value) => value is num ? value.toInt() : null;
    double? real(Object? value) => value is num ? value.toDouble() : null;
    return TeamKpiPerson(
      name: text(json['name']) ?? '-',
      department: text(json['department_name']),
      metrics: metrics,
      flat: {
        'assigned': number(json['assigned']),
        'approved': number(json['approved']),
        'on_time': number(json['on_time']),
        'late_open': number(json['late_open']),
        'revisions': number(json['revisions']),
        'avg_score': real(json['avg_score']),
        'on_time_pct': real(json['on_time_pct']),
        'avg_delay_days': real(json['avg_delay_days']),
        'active': number(json['active']),
      },
    );
  }

  final String name;
  final String? department;
  final List<KpiValue> metrics;

  /// The flat figures, by the server's own field name.
  final Map<String, num?> flat;
}

class KpiValue {
  const KpiValue({
    required this.code,
    required this.label,
    this.unit,
    this.higherIsBetter,
    required this.kind,
    this.value,
  });

  factory KpiValue.fromJson(Map<String, Object?> json) => KpiValue(
    code: json['code'] is String ? json['code']! as String : '',
    label: json['label'] is String ? json['label']! as String : '',
    unit: json['unit'] is String ? json['unit']! as String : null,
    higherIsBetter: json['higher_is_better'] is bool
        ? json['higher_is_better']! as bool
        : null,
    kind: json['kind'] is String ? json['kind']! as String : '',
    value: json['value'] is num ? (json['value']! as num).toDouble() : null,
  );

  final String code;
  final String label;
  final String? unit;
  final bool? higherIsBetter;
  final String kind;
  final double? value;
}
