/// Wire types for the ERP's sync protocol (protocol version 2).
///
/// These mirror the JSON the server returns from /sync/capabilities,
/// /sync/changes and /sync/mutations. Nothing here decides policy: the
/// server is the authority on what may be pulled, what may be queued and
/// what a write means. The client only carries and stores it.
library;

class Capabilities {
  const Capabilities({
    required this.protocolVersion,
    required this.pullTypes,
    required this.mutations,
    this.taskStatuses = const [],
    this.taskTransitions = const {},
  });

  /// The moves the server says are legal from [status]. Empty when the
  /// server did not send a graph (an older build), and the caller must then
  /// fall back to letting the server refuse.
  List<String> allowedFrom(String status) => taskTransitions[status] ?? const [];

  final int protocolVersion;
  final List<String> pullTypes;
  final List<MutationType> mutations;
  final List<String> taskStatuses;
  final Map<String, List<String>> taskTransitions;

  bool supports(String entityType, String action) =>
      mutations.any((m) => m.entityType == entityType && m.action == action);

  factory Capabilities.fromJson(Map<String, dynamic> json) => Capabilities(
        protocolVersion: json['protocol_version'] as int,
        pullTypes: (json['pull_entity_types'] as List).cast<String>(),
        mutations: (json['mutations'] as List)
            .map((m) => MutationType(
                  entityType: m['entity_type'] as String,
                  action: m['action'] as String,
                ))
            .toList(),
        taskStatuses: ((json['task_statuses'] as List?) ?? const []).cast<String>(),
        taskTransitions: ((json['task_transitions'] as Map?) ?? const {}).map(
          (key, value) => MapEntry(key as String, (value as List).cast<String>()),
        ),
      );
}

class MutationType {
  const MutationType({required this.entityType, required this.action});
  final String entityType;
  final String action;
}

class ChangeItem {
  const ChangeItem({
    required this.entityType,
    required this.entityId,
    required this.version,
    required this.updatedAt,
    required this.changeKind,
    required this.data,
  });

  final String entityType;
  final String entityId;
  final int? version;
  final String updatedAt;
  final String changeKind; // created | updated | deleted
  final Map<String, dynamic>? data;

  factory ChangeItem.fromJson(Map<String, dynamic> json) => ChangeItem(
        entityType: json['entity_type'] as String,
        entityId: json['entity_id'] as String,
        version: json['version'] as int?,
        updatedAt: (json['updated_at'] ?? '') as String,
        changeKind: (json['change_kind'] ?? 'updated') as String,
        data: (json['data'] as Map?)?.cast<String, dynamic>(),
      );
}

class ChangePage {
  const ChangePage({required this.items, required this.nextCursor});
  final List<ChangeItem> items;
  final String? nextCursor;

  factory ChangePage.fromJson(Map<String, dynamic> json) => ChangePage(
        items: (json['items'] as List)
            .map((i) => ChangeItem.fromJson((i as Map).cast<String, dynamic>()))
            .toList(),
        nextCursor: json['next_cursor'] as String?,
      );
}

/// One queued write, exactly as it is stored in the outbox and sent to the
/// server. `operationId` is the idempotency key: the server remembers it, so
/// a retry after a lost answer is answered `duplicate` instead of running
/// the write twice.
class OutboxOp {
  const OutboxOp({
    required this.operationId,
    required this.entityType,
    required this.entityId,
    required this.action,
    required this.payload,
    required this.baseVersion,
    required this.state,
    required this.attempts,
    this.lastError,
    this.serverResponse,
    this.createdAt = '',
  });

  final String operationId;
  final String entityType;
  final String entityId;
  final String action;
  final Map<String, dynamic> payload;
  final int? baseVersion;
  final String state; // pending | failed | applied | duplicate | conflict | rejected
  final int attempts;
  final String? lastError;
  final Map<String, dynamic>? serverResponse;
  final String createdAt;

  bool get isQueued => state == 'pending' || state == 'failed';
  bool get isRefused => state == 'conflict' || state == 'rejected';

  Map<String, dynamic> toJson() => {
        'operation_id': operationId,
        'entity_type': entityType,
        'entity_id': entityId.isEmpty ? null : entityId,
        'action': action,
        'payload': payload,
        'base_version': baseVersion,
        'client_timestamp': createdAt,
      };

  OutboxOp withState(String newState, {String? error, Map<String, dynamic>? response, int? attempts}) =>
      OutboxOp(
        operationId: operationId,
        entityType: entityType,
        entityId: entityId,
        action: action,
        payload: payload,
        baseVersion: baseVersion,
        state: newState,
        attempts: attempts ?? this.attempts,
        lastError: error ?? lastError,
        serverResponse: response ?? serverResponse,
        createdAt: createdAt,
      );

  /// The fields this person themselves typed. This is what may still be
  /// shown to them after the record stops being theirs.
  Map<String, dynamic> get ownChanges =>
      ((payload['changes'] as Map?) ?? const {}).cast<String, dynamic>();
}

class MutationOutcome {
  const MutationOutcome({
    required this.operationId,
    required this.status,
    this.serverVersion,
    this.error,
    this.data,
    this.serverEntityId,
  });

  final String operationId;
  final String status; // applied | duplicate | conflict | rejected | failed
  final int? serverVersion;
  final Map<String, dynamic>? error;
  final Map<String, dynamic>? data;
  final String? serverEntityId;

  factory MutationOutcome.fromJson(Map<String, dynamic> json) => MutationOutcome(
        operationId: json['operation_id'] as String,
        status: json['status'] as String,
        serverVersion: json['server_version'] as int?,
        error: (json['error'] as Map?)?.cast<String, dynamic>(),
        data: (json['data'] as Map?)?.cast<String, dynamic>(),
        serverEntityId: json['server_entity_id'] as String?,
      );

  /// A stable machine code for the refusal (`not_found`, `forbidden`,
  /// `version_conflict`, `business_rule`, ...). The screen turns it into the
  /// person's own language; the message below is the fallback.
  String? get code => error?['code'] as String?;

  /// The values the code needs to be said properly (which record, which field).
  Map<String, dynamic> get errorValues =>
      ((error?['values'] as Map?) ?? const {}).cast<String, dynamic>();

  /// The server's own sentence, safe to show a person.
  String get message => (error?['message'] as String?) ?? 'the server refused this change';

  List<String> get conflictingFields =>
      ((error?['conflicting_fields'] as List?) ?? const []).cast<String>();
}

class SyncReport {
  SyncReport({required this.pull, required this.sweep, required this.push});
  final Map<String, int> pull;
  final Map<String, SweepCounts> sweep;
  final PushReport push;
}

class SweepCounts {
  SweepCounts({required this.visible, required this.removed, required this.restored});
  final int visible;
  final int removed;
  final int restored;
}

class PushReport {
  PushReport(this.outcomes);
  final List<MutationOutcome> outcomes;
  int get applied => outcomes.where((o) => o.status == 'applied' || o.status == 'duplicate').length;
  int get conflicts => outcomes.where((o) => o.status == 'conflict').length;
  int get rejected => outcomes.where((o) => o.status == 'rejected').length;
  int get deferred => outcomes.where((o) => o.status == 'failed').length;
}
