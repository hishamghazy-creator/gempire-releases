/// The client records, read exactly as the web reads them.
///
/// The field names, their meaning and their nullability are the web's own
/// model (`web-erp/Features/Clients/Models/Client.cs`): the desktop does not
/// invent a second shape for the same row. A field the server stops sending
/// leaves a null here rather than a guessed value, and every screen shows the
/// dash the web shows for it.
library;

/// One row of `GET /internal/clients`, and the same body from
/// `GET /internal/clients/{id}`.
class ErpClient {
  const ErpClient({
    required this.id,
    required this.name,
    required this.stage,
    this.tierId,
    this.accountManagerUserId,
    this.createdAt,
    this.phone,
    this.address,
    this.email,
    this.notes,
    this.lifecycleStatus = 'Active',
    this.clientType,
    this.projectSpecs,
    this.shortBrief,
    this.isArchived = false,
  });

  factory ErpClient.fromJson(Map<String, dynamic> json) => ErpClient(
    id: _int(json['client_id']) ?? 0,
    name: _string(json['name']) ?? '',
    tierId: _int(json['classification_tier_id']),
    stage: _string(json['onboarding_status']) ?? '',
    accountManagerUserId: _int(json['account_manager_user_id']),
    createdAt: DateTime.tryParse(_string(json['created_at']) ?? ''),
    phone: _string(json['phone']),
    address: _string(json['address']),
    email: _string(json['email']),
    notes: _string(json['notes']),
    lifecycleStatus: _string(json['status']) ?? 'Active',
    isArchived: json['is_archived'] == true,
    clientType: _string(json['client_type']),
    projectSpecs: _string(json['project_specs']),
    shortBrief: _string(json['short_brief']),
  );

  final int id;
  final String name;
  final int? tierId;

  /// `onboarding_status`: Prospect / Onboarding / Active. Free text on the
  /// backend, so it is carried as it arrives and never re-mapped here.
  final String stage;
  final int? accountManagerUserId;
  final DateTime? createdAt;
  final String? phone, address, email, notes, clientType, projectSpecs, shortBrief;

  /// `status`: Active or Suspended. Orthogonal to [stage] - the web says so
  /// explicitly, and this screen keeps the two apart.
  final String lifecycleStatus;
  final bool isArchived;

  bool get isSuspended =>
      lifecycleStatus.toLowerCase() == 'suspended';

  /// The date the web prints as "عميل منذ". Null when the server sent none,
  /// which the web draws as an em dash.
  String get sinceIso => createdAt == null
      ? ''
      : '${createdAt!.year.toString().padLeft(4, '0')}-'
            '${createdAt!.month.toString().padLeft(2, '0')}-'
            '${createdAt!.day.toString().padLeft(2, '0')}';
}

/// The `{items, page, page_size, total}` envelope every staff list endpoint
/// returns. A bare array is accepted too, because that is what a proxy or an
/// older server answers, and a screen that blanks out on it is worse than one
/// that draws the rows it was given.
class ClientList {
  const ClientList(this.items, {this.total});
  final List<ErpClient> items;
  final int? total;

  static ClientList? fromJson(Object? json) {
    final Object? rawItems = json is Map ? json['items'] : json;
    if (rawItems is! List) return null;
    final items = <ErpClient>[];
    for (final row in rawItems) {
      if (row is Map<String, dynamic>) {
        final client = ErpClient.fromJson(row);
        if (client.id != 0) items.add(client);
      }
    }
    return ClientList(
      items,
      total: json is Map ? _int(json['total']) : null,
    );
  }
}

/// `GET /internal/clients/classification-tiers`.
class ClassificationTier {
  const ClassificationTier(this.id, this.name);
  final int id;
  final String name;

  static List<ClassificationTier> listFromJson(Object? json) {
    final raw = json is Map ? json['items'] : json;
    if (raw is! List) return const [];
    return [
      for (final row in raw)
        if (row is Map<String, dynamic> && _int(row['tier_id']) != null)
          ClassificationTier(
            _int(row['tier_id'])!,
            _string(row['tier_name']) ?? '',
          ),
    ];
  }
}

/// `GET /internal/clients/{id}/contacts`.
class ClientContact {
  const ClientContact({
    required this.id,
    required this.name,
    required this.isPrimary,
    required this.isActive,
  });

  factory ClientContact.fromJson(Map<String, dynamic> json) => ClientContact(
    id: _int(json['contact_id']) ?? 0,
    name: _string(json['name']) ?? '',
    isPrimary: json['is_primary'] == true,
    isActive: json['is_active'] != false,
  );

  final int id;
  final String name;
  final bool isPrimary, isActive;

  static List<ClientContact> listFromJson(Object? json) {
    final raw = json is Map ? json['items'] : json;
    if (raw is! List) return const [];
    return [
      for (final row in raw)
        if (row is Map<String, dynamic>) ClientContact.fromJson(row),
    ];
  }
}

int? _int(Object? value) => switch (value) {
  int v => v,
  num v => v.toInt(),
  String v => int.tryParse(v.trim()),
  _ => null,
};

/// An empty string is a value the server sent, and the web shows the field as
/// empty rather than as a dash. Only a missing key or null is "no value".
String? _string(Object? value) => switch (value) {
  String v => v,
  null => null,
  _ => value.toString(),
};
