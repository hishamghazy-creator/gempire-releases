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
import 'dart:io';
import 'dart:math';

import 'package:sqlite3/sqlite3.dart' show SqliteException;

import 'models.dart';
import 'store.dart';
import 'transport.dart';

class SyncEngine {
  SyncEngine({
    required this.store,
    required this.transport,
    String Function()? operationIdFactory,
  }) : _newOperationId = operationIdFactory ?? _randomOperationId;

  final LocalStore store;
  final SyncTransport transport;
  final String Function() _newOperationId;

  /// An operation id that never repeats: 128 random bits, made in memory.
  ///
  /// The id is the whole idempotency guarantee - the server answers a repeat of
  /// an id it has already run with `duplicate` instead of running the write
  /// twice - so it must never be derived from the clock (two writes in the same
  /// microsecond, or a clock stepped backwards by a time sync, would collide),
  /// and it must not need a write to allocate. A counter kept in the database
  /// would need one, and on a full disk that write fails before the person's
  /// words have been guarded: the id is made in memory so nothing has to be
  /// written to obtain one. The order writes are replayed in is the queue's own
  /// `seq` column, not the id.
  static String _randomOperationId() => 'op-${_randomHex(16)}';

  static String _randomHex(int bytes) {
    final random = Random.secure();
    return [
      for (var i = 0; i < bytes; i++) random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ].join();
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
    // What the pages need and this server does not carry. Written on every
    // fresh capability read, so a server that adds a type is noticed at the
    // next sync with no change here.
    store.setMeta('offline_missing_types', jsonEncode([
      for (final type in LocalStore.projected)
        if (!fresh.pullTypes.contains(type)) type,
    ]));
    return fresh;
  }

  Future<List<String>> _pullTypes() async {
    final caps = await capabilities();
    return caps?.pullTypes ?? const [];
  }

  /// The types the offline pages need that this server does not pull today.
  ///
  /// The client cannot invent them: `/sync/changes` answers for the types the
  /// server lists in `pull_entity_types`, and a type it does not list is a
  /// refused call, not a row. So the gap is named and kept in the file, which
  /// is what lets a screen say what is missing instead of showing an empty page
  /// that looks like an empty company.
  List<String> get missingOfflineTypes {
    final raw = store.meta('offline_missing_types');
    if (raw == null || raw.isEmpty) return const [];
    try {
      return (jsonDecode(raw) as List).cast<String>();
    } on FormatException {
      return const [];
    }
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
        final next = page.nextCursor;
        // A cursor that does not move forward, or an empty page, ends this
        // entity type. Following either one would spin forever.
        if (next == null || next.isEmpty || next == cursor || page.items.isEmpty) break;
        cursor = next;
        store.setMeta('cursor:$entityType', next);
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
  ///
  /// Nothing is blanked unless the full list arrived: a failed read throws out
  /// of here before any row is hidden, so a broken line is never mistaken for
  /// a person losing their work.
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
        final next = page.nextCursor;
        if (next == null || next.isEmpty || next == cursor || page.items.isEmpty) break;
        cursor = next;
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
  /// Writes this PC could not save at all, kept in memory so they do not
  /// vanish. Keyed by the account's file, so a new engine on the same account
  /// (a lock and unlock) still has them, and a second account never sees them.
  static final Map<String, List<UnsavedWrite>> _unsavedByAccount = {};

  List<UnsavedWrite> get _unsaved => _unsavedByAccount.putIfAbsent(store.path, () => []);

  /// The words this PC could not save, newest first.
  ///
  /// These are NOT on disk and were NOT sent. They are held for this run of
  /// the app only: with no room on the disk there is nowhere to write them.
  /// The screen shows them with their [UnsavedWrite.message] so the person can
  /// copy them out, free space, and try again.
  List<UnsavedWrite> unsavedWrites() => List.unmodifiable(_unsaved);

  /// Tries to save one unsaved write again, with the operation id it already
  /// has (nothing with that id ever reached the server, so it is still unused).
  ///
  /// Returns true when the words are now queued, or no longer need to be (the
  /// server already holds them); false when this PC still cannot save it, in
  /// which case the words stay in memory.
  bool retryUnsaved(String unsavedId) {
    final index = _unsaved.indexWhere((w) => w.id == unsavedId);
    if (index < 0) return false;
    final write = _unsaved[index];
    try {
      switch (write.entityType) {
        case 'task':
          final taskId = int.tryParse(write.entityId);
          if (taskId == null) return false;
          store.queueTaskEdit(
            taskId,
            title: write.changes['title'] as String?,
            description: write.changes['description'] as String?,
            status: write.changes['status'] as String?,
            operationId: write.operationId,
          );
        case 'task_comment':
          final taskId = int.tryParse(write.entityId);
          if (taskId == null) return false;
          store.queueComment(taskId, '${write.changes['text'] ?? ''}', operationId: write.operationId);
        case 'hr_leave_request':
          store.queueLeaveRequest(
            '${write.changes['start_date'] ?? ''}',
            '${write.changes['end_date'] ?? ''}',
            write.changes['reason'] as String?,
            operationId: write.operationId,
          );
        case 'attendance_correction':
          store.queueAttendanceCorrection(
            workDate: '${write.changes['work_date'] ?? ''}',
            checkInAt: write.changes['check_in_at'] as String?,
            checkOutAt: write.changes['check_out_at'] as String?,
            reason: '${write.changes['reason'] ?? ''}',
            operationId: write.operationId,
          );
        case 'notification':
          final id = int.tryParse(write.entityId);
          if (id == null) return false;
          store.markNotificationRead(id, operationId: write.operationId);
        default:
          return false;
      }
      // Either it is queued now, or it had nothing left to change.
      _unsaved.removeAt(index);
      return true;
    } on StateError {
      // The record is no longer in this person's mirror, so there is nothing
      // to queue it against. The words stay in memory; they can still be
      // copied out or dropped.
      return false;
    } on Object catch (error) {
      if (!_isStorageFailure(error)) rethrow;
      return false;
    }
  }

  /// Drops one unsaved write. The person has copied it out or given up on it;
  /// either way they have decided, so it is not kept.
  bool discardUnsaved(String unsavedId) {
    final before = _unsaved.length;
    _unsaved.removeWhere((w) => w.id == unsavedId);
    return _unsaved.length != before;
  }

  static bool _isStorageFailure(Object error) =>
      error is SqliteException || error is FileSystemException;

  static String _storageCode(Object error) =>
      error is SqliteException && error.resultCode == 13 ? 'disk_full' : 'storage_failed';

  static String _storageMessage(String code) => code == 'disk_full'
      ? 'this PC could not save it: its disk is full'
      : 'this PC could not save it';

  /// Keeps the words in memory and hands back a receipt that says plainly that
  /// nothing was saved. Called only for a storage failure: any other error is
  /// a real error and is thrown.
  WriteReceipt _keepUnsaved({
    required String operationId,
    required String entityType,
    required String entityId,
    required Map<String, dynamic> changes,
    required Object error,
  }) {
    final code = _storageCode(error);
    // Random, not a clock: two writes kept in the same microsecond must not
    // share an id, and a clock stepped backwards must not repeat one.
    final id = 'unsaved-${_randomHex(8)}';
    _unsaved.insert(
      0,
      UnsavedWrite(
        id: id,
        operationId: operationId,
        entityType: entityType,
        entityId: entityId,
        changes: Map.unmodifiable(changes),
        code: code,
        message: _storageMessage(code),
        createdAt: DateTime.now().toUtc().toIso8601String(),
      ),
    );
    return WriteReceipt.unsaved(id, code, _storageMessage(code));
  }

  /// Saves an edit in the local database first, and queues it. Works with no
  /// network: nothing here calls the server.
  ///
  /// If this PC cannot write its own file (a full disk), the words are kept in
  /// memory and the receipt says they were not saved. They are never silently
  /// dropped, and never shown as sent.
  WriteReceipt editTask(int taskId, {String? title, String? description, String? status}) {
    final caps = store.meta('capabilities');
    if (caps != null) {
      final parsed = Capabilities.fromJson(jsonDecode(caps) as Map<String, dynamic>);
      final action = (title == null && description == null) ? 'transition' : 'update';
      if (!parsed.supports('task', action)) {
        throw StateError('this server does not accept queued "$action" writes for tasks');
      }
    }
    final opId = _newOperationId();
    try {
      final queued = store.queueTaskEdit(
        taskId,
        title: title,
        description: description,
        status: status,
        operationId: opId,
      );
      return queued ? WriteReceipt.queued(opId) : const WriteReceipt.nothing();
    } on Object catch (error) {
      if (!_isStorageFailure(error)) rethrow;
      // With no room to write, the comparison the store would have made has
      // to be made here: the row is still readable, so a person who typed
      // what was already there is not told their no-change was lost.
      final row = store.task(taskId);
      final nothingToDo = row != null &&
          (title == null || title == row.title) &&
          (description == null || description == row.description) &&
          (status == null || status == row.status);
      if (nothingToDo) return const WriteReceipt.nothing();
      return _keepUnsaved(
        operationId: opId,
        entityType: 'task',
        entityId: '$taskId',
        changes: {
          if (title != null) 'title': title,
          if (description != null) 'description': description,
          if (status != null) 'status': status,
        },
        error: error,
      );
    }
  }

  /// Queues a comment on a task. Refused only when the server does not
  /// advertise the mutation, which is exactly what the cached capabilities
  /// say it will accept.
  WriteReceipt addComment(int taskId, String text) {
    final caps = store.meta('capabilities');
    if (caps != null) {
      final parsed = Capabilities.fromJson(jsonDecode(caps) as Map<String, dynamic>);
      if (!parsed.supports('task_comment', 'create')) {
        throw StateError('this server does not accept queued comments');
      }
    }
    final opId = _newOperationId();
    try {
      store.queueComment(taskId, text, operationId: opId);
      return WriteReceipt.queued(opId);
    } on Object catch (error) {
      if (!_isStorageFailure(error)) rethrow;
      return _keepUnsaved(
        operationId: opId,
        entityType: 'task_comment',
        entityId: '$taskId',
        changes: {'text': text},
        error: error,
      );
    }
  }

  // ------------------------------------------------------------ notifications
  List<NotificationRow> notifications() => store.notifications();

  int unreadNotifications() => store.notifications().where((n) => n.unread).length;

  /// Marks one read: the mirror changes now, the write is queued, and the
  /// server's `notification.read` is idempotent so a replay is harmless.
  WriteReceipt markNotificationRead(int notificationId) {
    final caps = store.meta('capabilities');
    if (caps != null) {
      final parsed = Capabilities.fromJson(jsonDecode(caps) as Map<String, dynamic>);
      if (!parsed.supports('notification', 'read')) {
        throw StateError('this server does not accept queued notification reads');
      }
    }
    final opId = _newOperationId();
    try {
      store.markNotificationRead(notificationId, operationId: opId);
      return WriteReceipt.queued(opId);
    } on Object catch (error) {
      if (!_isStorageFailure(error)) rethrow;
      return _keepUnsaved(
        operationId: opId,
        entityType: 'notification',
        entityId: '$notificationId',
        changes: const {},
        error: error,
      );
    }
  }

  // ------------------------------------------------- attendance (online + claim)
  /// The punch itself: online only, by design. It throws when there is no
  /// line; the screen says so before the person taps, and again after.
  Future<Map<String, dynamic>> punchIn({String? officeCode}) =>
      transport.post('/attendance/check-in', {if (officeCode != null) 'office_code': officeCode});

  Future<Map<String, dynamic>> punchOut({String? officeCode}) =>
      transport.post('/attendance/check-out', {if (officeCode != null) 'office_code': officeCode});

  /// A claim about a day's punch, queued offline and decided by a coordinator.
  WriteReceipt requestAttendanceCorrection({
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
    try {
      store.queueAttendanceCorrection(
        workDate: workDate,
        checkInAt: checkInAt,
        checkOutAt: checkOutAt,
        reason: reason,
        operationId: opId,
      );
      return WriteReceipt.queued(opId);
    } on Object catch (error) {
      if (!_isStorageFailure(error)) rethrow;
      return _keepUnsaved(
        operationId: opId,
        entityType: 'attendance_correction',
        entityId: '',
        changes: {
          'work_date': workDate,
          if (checkInAt != null) 'check_in_at': checkInAt,
          if (checkOutAt != null) 'check_out_at': checkOutAt,
          'reason': reason,
        },
        error: error,
      );
    }
  }

  List<OutboxOp> queuedCorrections() => store.queuedCorrections();

  List<Map<String, dynamic>> serverCorrections() => store.serverCorrections();

  List<Map<String, dynamic>> serverLeaves() => store.serverLeaves();

  /// Queues a leave request (the write that is complete when it is typed).
  WriteReceipt requestLeave({required String startDate, required String endDate, String? reason}) {
    final caps = store.meta('capabilities');
    if (caps != null) {
      final parsed = Capabilities.fromJson(jsonDecode(caps) as Map<String, dynamic>);
      if (!parsed.supports('hr_leave_request', 'create')) {
        throw StateError('this server does not accept queued leave requests');
      }
    }
    final opId = _newOperationId();
    try {
      store.queueLeaveRequest(startDate, endDate, reason, operationId: opId);
      return WriteReceipt.queued(opId);
    } on Object catch (error) {
      if (!_isStorageFailure(error)) rethrow;
      return _keepUnsaved(
        operationId: opId,
        entityType: 'hr_leave_request',
        entityId: '',
        changes: {'start_date': startDate, 'end_date': endDate, 'reason': reason ?? ''},
        error: error,
      );
    }
  }

  // -------------------------------------------------- writes on any record
  /// Whether the server accepts a queued write of this kind.
  ///
  /// Read from the cached capabilities, so it answers with no line: the whole
  /// point is to know before the person taps, while they are offline. A build
  /// that has never reached the server answers false and the screen says the
  /// button needs a line once; it never guesses.
  bool canQueue(String entityType, String action) {
    final cached = store.meta('capabilities');
    if (cached == null) return false;
    final caps = Capabilities.fromJson(jsonDecode(cached) as Map<String, dynamic>);
    return caps.supports(entityType, action);
  }

  /// Queues one write on a record the server declares it accepts: a field
  /// merge for an update, a route body for an action.
  ///
  /// The write goes into this PC's outbox in order and the mirror shows it at
  /// once; the server runs it when the line comes back. Throws [StateError]
  /// when the server does not declare the mutation or the record is not in
  /// this person's mirror, and keeps the words in memory when this PC cannot
  /// write its own file.
  WriteReceipt queueWrite(
    String entityType,
    String entityId, {
    required String action,
    Map<String, dynamic> changes = const {},
    Map<String, dynamic>? body,
    Map<String, dynamic>? shown,
    int? baseVersion,
  }) {
    if (!canQueue(entityType, action)) {
      throw StateError('this server does not accept queued "$entityType.$action" writes');
    }
    final opId = _newOperationId();
    try {
      final queued = store.queueEntityWrite(
        entityType,
        entityId,
        action: action,
        changes: changes,
        body: body,
        shown: shown,
        baseVersion: baseVersion,
        operationId: opId,
      );
      return queued ? WriteReceipt.queued(opId) : const WriteReceipt.nothing();
    } on Object catch (error) {
      if (!_isStorageFailure(error)) rethrow;
      return _keepUnsaved(
        operationId: opId,
        entityType: entityType,
        entityId: entityId,
        changes: {...changes, if (body != null) ...body, ...?shown},
        error: error,
      );
    }
  }

  /// The writes standing over one record, oldest first.
  List<OutboxOp> opsForEntity(String entityType, String entityId) =>
      store.opsForEntity(entityType, entityId);

  // -------------------------------------------------------------------- push
  /// Sends the outbox in order, one operation at a time, and records what each
  /// answer means.
  ///
  /// Nothing is ever dropped. A write that cannot be delivered stays queued
  /// with the same operation id and the reason it is still waiting; a write
  /// the server refused stays in the outbox in a final state, with the
  /// server's own reason, and is not sent again.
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
        if (result.isEmpty) {
          // The server answered without an answer for this write. It may or
          // may not have run: keep it queued and say so rather than calling
          // it sent.
          store.recordAttempt(op.operationId, 'the server did not answer for this write');
          break;
        }
        final outcome = result.first;
        if (outcome.operationId != op.operationId) {
          // An answer about a different operation must never be recorded
          // against this one: that is how a write gets marked sent without
          // having been sent.
          store.recordAttempt(op.operationId, 'the server answered about a different write');
          break;
        }
        store.recordOutcome(op, outcome);
        outcomes.add(outcome);
      } on SyncAuthException {
        // The session is no longer good: stop, keep everything queued.
        rethrow;
      } catch (error) {
        // Transient, or a malformed answer: leave it queued for the next run,
        // with the reason on the row. Writing that reason is itself a write,
        // so it can fail on a full disk; the operation stays queued either way
        // (its row is untouched by the rolled-back transaction), which is the
        // part that matters.
        try {
          store.recordAttempt(op.operationId, '$error');
        } on Object {
          // the queue keeps the write; only the note is lost
        }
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

  // ------------------------------------------------- what a refusal leaves
  /// The writes on one task that the server refused and that are still
  /// standing over it: the person's own words, waiting for a decision.
  List<OutboxOp> refusedWritesFor(int taskId) => store.refusedOps('task', '$taskId');

  /// "Take the server's": the person gives up on their refused words and the
  /// record goes back to showing the server's copy. Returns how many refused
  /// writes were dropped (0 when there was nothing refused).
  int takeServerValue(int taskId) => store.takeServerValue(taskId);

  /// "Try again": the person's refused words are sent again as a **new**
  /// operation with a new operation id, based on what the server holds now.
  /// Returns the new operation id, or null when there is nothing to send back
  /// (no refusal on the task, or the task is no longer theirs).
  String? retryRefused(int taskId) {
    final opId = _newOperationId();
    return store.retryRefused(taskId, operationId: opId);
  }

  Future<bool> online() => transport.ping();
}
