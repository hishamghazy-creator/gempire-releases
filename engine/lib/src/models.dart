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
    this.confirmed = true,
    this.seq = 0,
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

  /// False while the server has accepted this write but its own copy of the
  /// record has not been seen to contain it. The person keeps seeing their
  /// own words until then: an answer that says `applied` is not proof that
  /// the row now shows it.
  final bool confirmed;

  /// This write's position in this PC's queue, assigned when it was saved.
  ///
  /// The queue is replayed in this order and the person's unaccepted words are
  /// laid over the record in this order. It is a counter, not a timestamp, so
  /// a clock that steps backwards cannot reorder the queue and replay an older
  /// edit after a newer one.
  final int seq;

  /// Still waiting for a line: the person's text is shown as waiting, and it
  /// will be sent again with this same operation id.
  bool get isWaiting => state == 'pending' || state == 'failed';

  bool get isQueued => isWaiting;
  bool get isRefused => state == 'conflict' || state == 'rejected';
  bool get isDone => state == 'applied' || state == 'duplicate';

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
        confirmed: confirmed,
        seq: seq,
      );

  /// The fields this person themselves typed. This is what may still be
  /// shown to them after the record stops being theirs.
  Map<String, dynamic> get ownChanges =>
      ((payload['changes'] as Map?) ?? const {}).cast<String, dynamic>();

  /// What this person is shown for the record while the write waits, when it
  /// is not a field the server merges.
  ///
  /// A queued move, for instance, has no field of its own to merge: the server
  /// decides which stage row the card lands on. Its `shown` values put the
  /// card where the person sent it so the board does not argue with them, and
  /// they are never sent as a merge and never used to decide the write landed.
  Map<String, dynamic> get shownChanges =>
      ((payload['shown'] as Map?) ?? const {}).cast<String, dynamic>();

  /// The route parameters of an action (`move`, `submit`, ...). An update has
  /// none: its whole meaning is [ownChanges].
  Map<String, dynamic>? get actionBody =>
      (payload['body'] as Map?)?.cast<String, dynamic>();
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

/// What happened to one write the person just made.
///
/// Three answers, and the screen must be able to tell them apart:
///
///  * [operationId] set: it is saved in this PC's file and waiting for a line.
///  * [unsavedId] set: this PC could not save it at all (a full disk, a broken
///    file). The words are held in memory for this run of the app so the
///    person can see them, copy them out, free space and try again. Nothing
///    about it is on disk, and nothing about it was sent.
///  * neither: there was nothing to save (the person typed what was already
///    there).
class WriteReceipt {
  const WriteReceipt.queued(this.operationId)
      : unsavedId = null,
        code = null,
        message = null;

  const WriteReceipt.nothing()
      : operationId = null,
        unsavedId = null,
        code = null,
        message = null;

  const WriteReceipt.unsaved(this.unsavedId, this.code, this.message) : operationId = null;

  /// The operation id this write was queued under.
  final String? operationId;

  /// The id of the in-memory copy, when this PC could not save the write.
  final String? unsavedId;

  /// A stable word for why it could not be saved (`disk_full`,
  /// `storage_failed`), so the screen can phrase it in the person's language.
  final String? code;

  /// A plain sentence, the fallback when the screen has no phrase for [code].
  final String? message;

  bool get queued => operationId != null;

  /// True when the words exist only in memory: they are NOT on disk and were
  /// NOT sent. The screen must say so; it must never show them as saved.
  bool get notSaved => unsavedId != null;

  bool get nothingToDo => operationId == null && unsavedId == null;
}

/// A write this PC could not save, kept in memory so it does not vanish.
///
/// It lives only for as long as the app is running: with no room on the disk
/// there is nowhere to write it. [changes] is exactly what the person typed,
/// so the screen can show it, offer to copy it out, and offer to try again
/// once space is freed.
class UnsavedWrite {
  const UnsavedWrite({
    required this.id,
    required this.operationId,
    required this.entityType,
    required this.entityId,
    required this.changes,
    required this.code,
    required this.message,
    required this.createdAt,
  });

  final String id;

  /// The operation id this write will use if it is saved later. Reusing it is
  /// safe: nothing with this id ever reached the server.
  final String operationId;
  final String entityType;
  final String entityId;

  /// The person's own words.
  final Map<String, dynamic> changes;
  final String code;
  final String message;
  final String createdAt;
}
