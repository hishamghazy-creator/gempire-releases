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

// ---------------------------------------------------------------- service lines

/// One row of `GET /internal/services?client_id=`: a service line attached to
/// this client. The web reads the same endpoint and the same three fields.
class ClientService {
  const ClientService({
    required this.id,
    required this.clientId,
    required this.name,
  });

  final int id;
  final int clientId;

  /// `service_line_name`, in the catalogue's own capitals ("SOCIAL MEDIA").
  /// It is drawn as the server sent it; the web does not re-case it either.
  final String name;

  static List<ClientService> listFromJson(Object? json, int clientId) {
    final raw = json is Map ? json['items'] : json;
    if (raw is! List) return const [];
    return [
      for (final row in raw)
        if (row is Map<String, dynamic>)
          if ((_int(row['client_id']) ?? clientId) == clientId)
            ClientService(
              id: _int(row['service_id']) ?? 0,
              clientId: clientId,
              name: _string(row['service_line_name']) ?? '',
            ),
    ];
  }
}

/// One row of `GET /service-lines`: the company's catalogue of service lines,
/// which is what the web's «إضافة خدمة» picker offers.
class ServiceLineOption {
  const ServiceLineOption({required this.id, required this.name});

  final int id;
  final String name;

  static List<ServiceLineOption> listFromJson(Object? json) {
    final raw = json is Map ? json['items'] : json;
    if (raw is! List) return const [];
    return [
      for (final row in raw)
        if (row is Map<String, dynamic>)
          if ((_string(row['status']) ?? 'active') == 'active')
            ServiceLineOption(
              id: _int(row['service_line_id']) ?? 0,
              name: _string(row['name']) ?? '',
            ),
    ];
  }
}

/// One row of `GET /internal/projects`, cut down to what this page draws: the
/// name under its service line and the status the web prints as a pill.
class ClientProject {
  const ClientProject({
    required this.id,
    required this.serviceId,
    required this.name,
    required this.status,
    required this.isArchived,
  });

  final int id;
  final int? serviceId;
  final String name;

  /// `status`: Active / On Hold / Delayed / Completed / Draft. Free text on the
  /// backend, so it is carried as it arrives.
  final String status;
  final bool isArchived;

  /// The two states the web treats as needing someone's attention. A project
  /// the account manager put On Hold, or one the work has run past, is the
  /// «المعرّضة للخطر» half of the attention card.
  bool get needsAttention =>
      !isArchived && (status == 'On Hold' || status == 'Delayed');

  static List<ClientProject> listFromJson(Object? json, int clientId) {
    final raw = json is Map ? json['items'] : json;
    if (raw is! List) return const [];
    return [
      for (final row in raw)
        if (row is Map<String, dynamic>)
          if ((_int(row['client_id']) ?? -1) == clientId)
            ClientProject(
              id: _int(row['project_id']) ?? 0,
              serviceId: _int(row['service_id']),
              name: _string(row['name']) ?? '',
              status: _string(row['status']) ?? '',
              isArchived: row['is_archived'] == true,
            ),
    ];
  }
}

// ------------------------------------------------------------------- activity

/// One row of `GET /audit-events?related_workflow_instance_ids=`.
///
/// The client's feed is the audit trail of the workflows under its projects -
/// the web asks for exactly these ids and draws `occurred_at`, `action` and the
/// actor. Nothing is summarised here: the action code is translated by
/// [auditActionLabel] and the actor by [auditActorLabel], both in one place.
class ClientAuditEvent {
  const ClientAuditEvent({
    required this.id,
    required this.occurredAt,
    required this.action,
    required this.actorType,
    required this.actorUserId,
    required this.reason,
  });

  final int id;
  final String occurredAt;
  final String action;
  final String actorType;
  final int? actorUserId;
  final String? reason;

  static List<ClientAuditEvent> listFromJson(Object? json) {
    final raw = json is Map ? json['items'] : json;
    if (raw is! List) return const [];
    return [
      for (final row in raw)
        if (row is Map<String, dynamic>)
          ClientAuditEvent(
            id: _int(row['audit_event_id']) ?? 0,
            occurredAt: _string(row['occurred_at']) ?? '',
            action: _string(row['action']) ?? '',
            actorType: _string(row['actor_type']) ?? '',
            actorUserId: _int(row['actor_user_id']),
            reason: _string(row['reason']),
          ),
    ];
  }
}

/// A project's status in the words the web uses for it. The server sends the
/// English code; the Arabic screen prints the word the web prints.
String clientProjectStatusLabel(String status, bool arabic) {
  if (!arabic) return status;
  return switch (status) {
    'Active' => 'نشط',
    'On Hold' => 'معلّق',
    'Delayed' => 'متأخر',
    'Completed' => 'مكتمل',
    'Draft' => 'مسودة',
    _ => status,
  };
}

/// The action codes the feed actually carries, in the words the web prints.
/// The web's own labels are English sentences built from the code; a code this
/// table has never seen is shown with its underscores turned into spaces
/// rather than as a blank row.
String auditActionLabel(String action) => switch (action) {
  'workflow_created' => 'Workflow created',
  'workflow_stage_created' => 'Workflow stage created',
  'workflow_cancelled' => 'Workflow cancelled',
  'workflow_stage_cancelled_with_task' => 'Workflow stage cancelled with task',
  'workflow_purged' => 'Workflow purged',
  _ => action.isEmpty
      ? '—'
      : '${action[0].toUpperCase()}${action.substring(1).replaceAll('_', ' ')}',
};

/// `Internal user #1`, the web's own way of naming the actor of a row.
String auditActorLabel(ClientAuditEvent event) => switch (event.actorType) {
  'internal_user' => 'Internal user #${event.actorUserId ?? 0}',
  'client_contact' => 'Client contact',
  '' => '—',
  final other => other.replaceAll('_', ' '),
};
