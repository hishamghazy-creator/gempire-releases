/// The sync engine: the piece that is shared by the phone and the Windows
/// desktop app.
///
/// It owns four things and nothing else:
///   * what is in the local mirror, and what this person is still allowed to
///     see of it (the visibility sweep),
///   * the outbox of writes made with no network,
///   * what each server answer means for the screen (applied, conflict,
///     refused, deferred),
///   * the order those happen in.
///
/// It does not decide permissions, business rules or merges. The server does
/// that, by running the real route handler for every queued write.
library;

import 'dart:convert';

import 'models.dart';
import 'store.dart';
import 'transport.dart';

class SyncEngine {
  SyncEngine({
    required this.store,
    required this.transport,
    String Function()? operationIdFactory,
  }) : _newOperationId = operationIdFactory ?? _defaultOperationId;

  final LocalStore store;
  final SyncTransport transport;
  final String Function() _newOperationId;

  static int _counter = 0;
  static String _defaultOperationId() {
    _counter++;
    final micros = DateTime.now().microsecondsSinceEpoch;
    return 'op-$micros-$_counter';
  }

  // ------------------------------------------------------------ capabilities
  /// What the server says it can sync. Cached in the local database so an
  /// offline app still knows what it is allowed to queue.
  Future<Capabilities?> capabilities({bool refresh = false}) async {
    final cached = store.meta('capabilities');
    if (!refresh && cached != null) {
      return Capabilities.fromJson(jsonDecode(cached) as Map<String, dynamic>);
    }
    final fresh = await transport.capabilities();
    store.setMeta('capabilities', jsonEncode({
      'protocol_version': fresh.protocolVersion,
      'pull_entity_types': fresh.pullTypes,
      'mutations': fresh.mutations.map((m) => {'entity_type': m.entityType, 'action': m.action}).toList(),
      'task_statuses': fresh.taskStatuses,
      'task_transitions': fresh.taskTransitions,
    }));
    return fresh;
  }

  Future<List<String>> _pullTypes() async {
    final caps = await capabilities();
    return caps?.pullTypes ?? const [];
  }

  // ------------------------------------------------------------------- pull
  /// Incremental pull: only what changed since the last run.
  Future<Map<String, int>> pull() async {
    final report = <String, int>{};
    for (final entityType in await _pullTypes()) {
      var cursor = store.meta('cursor:$entityType');
      var changed = 0;
      while (true) {
        final page = await transport.changes(entityType: entityType, cursor: cursor, limit: 100);
        for (final item in page.items) {
          store.upsertEntity(item);
          changed++;
        }
        if (page.nextCursor == null) {
          if (cursor != null && page.items.isNotEmpty) {
            store.setMeta('cursor:$entityType', page.nextCursor ?? '');
          }
          break;
        }
        cursor = page.nextCursor;
        store.setMeta('cursor:$entityType', cursor!);
      }
      report[entityType] = changed;
    }
    store.setMeta('last_pull_at', DateTime.now().toUtc().toIso8601String());
    return report;
  }

  /// The visibility sweep. Re-reads the full list the server will give this
  /// person and takes out of the readable mirror everything it no longer
  /// returns, blanking that content locally. Losing access therefore looks
  /// like a deletion, not like stale data.
  Future<Map<String, SweepCounts>> sweep() async {
    final report = <String, SweepCounts>{};
    for (final entityType in await _pullTypes()) {
      final visible = <String>{};
      String? cursor;
      while (true) {
        final page = await transport.changes(entityType: entityType, cursor: cursor, limit: 100);
        for (final item in page.items) {
          visible.add(item.entityId);
          store.upsertEntity(item);
        }
        if (page.nextCursor == null) break;
        cursor = page.nextCursor;
      }
      final counts = store.hideMissing(entityType, visible);
      report[entityType] = SweepCounts(
        visible: visible.length,
        removed: counts.removed,
        restored: counts.restored,
      );
    }
    return report;
  }

  // ------------------------------------------------------------------- write
  /// Saves an edit in the local database first, and queues it. Works with no
  /// network: nothing here calls the server.
  String? editTask(int taskId, {String? title, String? description, String? status}) {
    final caps = store.meta('capabilities');
    if (caps != null) {
      final parsed = Capabilities.fromJson(jsonDecode(caps) as Map<String, dynamic>);
      final action = (title == null && description == null) ? 'transition' : 'update';
      if (!parsed.supports('task', action)) {
        throw StateError('this server does not accept queued "$action" writes for tasks');
      }
    }
    final before = store.allOps().length;
    final opId = _newOperationId();
    store.queueTaskEdit(taskId, title: title, description: description, status: status, operationId: opId);
    return store.allOps().length == before ? null : opId;
  }

  /// Queues a comment on a task. Refused only when the server does not
  /// advertise the mutation, which is exactly what the cached capabilities
  /// say it will accept.
  String? addComment(int taskId, String text) {
    final caps = store.meta('capabilities');
    if (caps != null) {
      final parsed = Capabilities.fromJson(jsonDecode(caps) as Map<String, dynamic>);
      if (!parsed.supports('task_comment', 'create')) {
        throw StateError('this server does not accept queued comments');
      }
    }
    final opId = _newOperationId();
    store.queueComment(taskId, text, operationId: opId);
    return opId;
  }

  // ------------------------------------------------------------ notifications
  List<NotificationRow> notifications() => store.notifications();

  int unreadNotifications() => store.notifications().where((n) => n.unread).length;

  /// Marks one read: the mirror changes now, the write is queued, and the
  /// server's `notification.read` is idempotent so a replay is harmless.
  String? markNotificationRead(int notificationId) {
    final caps = store.meta('capabilities');
    if (caps != null) {
      final parsed = Capabilities.fromJson(jsonDecode(caps) as Map<String, dynamic>);
      if (!parsed.supports('notification', 'read')) {
        throw StateError('this server does not accept queued notification reads');
      }
    }
    final opId = _newOperationId();
    store.queueNotificationRead(notificationId, operationId: opId);
    store.markNotificationReadLocal(notificationId);
    return opId;
  }

  // ------------------------------------------------- attendance (online + claim)
  /// The punch itself: online only, by design. It throws when there is no
  /// line; the screen says so before the person taps, and again after.
  Future<Map<String, dynamic>> punchIn({String? officeCode}) =>
      transport.post('/attendance/check-in', {if (officeCode != null) 'office_code': officeCode});

  Future<Map<String, dynamic>> punchOut({String? officeCode}) =>
      transport.post('/attendance/check-out', {if (officeCode != null) 'office_code': officeCode});

  /// A claim about a day's punch, queued offline and decided by a coordinator.
  String? requestAttendanceCorrection({
    required String workDate,
    String? checkInAt,
    String? checkOutAt,
    required String reason,
  }) {
    final caps = store.meta('capabilities');
    if (caps != null) {
      final parsed = Capabilities.fromJson(jsonDecode(caps) as Map<String, dynamic>);
      if (!parsed.supports('attendance_correction', 'create')) {
        throw StateError('this server does not accept queued attendance corrections');
      }
    }
    final opId = _newOperationId();
    store.queueAttendanceCorrection(
      workDate: workDate,
      checkInAt: checkInAt,
      checkOutAt: checkOutAt,
      reason: reason,
      operationId: opId,
    );
    return opId;
  }

  List<OutboxOp> queuedCorrections() => store.queuedCorrections();

  List<Map<String, dynamic>> serverCorrections() => store.serverCorrections();

  List<Map<String, dynamic>> serverLeaves() => store.serverLeaves();

  /// Queues a leave request (the write that is complete when it is typed).
  String? requestLeave({required String startDate, required String endDate, String? reason}) {
    final caps = store.meta('capabilities');
    if (caps != null) {
      final parsed = Capabilities.fromJson(jsonDecode(caps) as Map<String, dynamic>);
      if (!parsed.supports('hr_leave_request', 'create')) {
        throw StateError('this server does not accept queued leave requests');
      }
    }
    final opId = _newOperationId();
    store.queueLeaveRequest(startDate, endDate, reason, operationId: opId);
    return opId;
  }

  // -------------------------------------------------------------------- push
  /// Sends the outbox in order and records what each answer means.
  /// A transport failure leaves the operation queued; nothing is ever
  /// dropped on a refusal.
  Future<PushReport> push() async {
    final ops = store.queuedOps();
    if (ops.isEmpty) return PushReport(const []);
    if (!await transport.ping()) {
      return PushReport(const []);
    }
    final outcomes = <MutationOutcome>[];
    for (final op in ops) {
      try {
        final result = await transport.mutate([op]);
        if (result.isEmpty) continue;
        final outcome = result.first;
        store.recordOutcome(op, outcome);
        outcomes.add(outcome);
      } on SyncAuthException {
        // The session is no longer good: stop, keep everything queued.
        rethrow;
      } on Exception {
        // Transient: leave it queued for the next run.
        break;
      }
    }
    return PushReport(outcomes);
  }

  /// Pull, then sweep, then push, then pull and sweep again for whatever the
  /// push touched -- so the screen ends on server truth.
  Future<SyncReport> sync() async {
    final pullReport = await pull();
    final sweepReport = await sweep();
    final pushReport = await push();
    if (pushReport.outcomes.isNotEmpty) {
      await pull();
      await sweep();
    }
    return SyncReport(pull: pullReport, sweep: sweepReport, push: pushReport);
  }

  /// The moves the server says are legal from [status], from the cached
  /// capabilities so it works with no network. Empty when the server sent no
  /// graph; the caller then offers nothing and says why.
  List<String> allowedStatuses(String status) {
    final cached = store.meta('capabilities');
    if (cached == null) return const [];
    final caps = Capabilities.fromJson(jsonDecode(cached) as Map<String, dynamic>);
    return caps.allowedFrom(status);
  }

  // ------------------------------------------------------------------ reads
  List<TaskRow> visibleTasks() => store.tasks();

  List<RefusedRow> refusedAndGone() => store.refusedAndGone();

  Future<bool> online() => transport.ping();
}
