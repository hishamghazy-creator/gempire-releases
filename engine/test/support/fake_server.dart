/// A fake server for the hardening tests.
///
/// It behaves the way the ERP's sync endpoints are documented to behave:
/// field-level three-way merge on `base_values`, operation ids remembered so a
/// repeat is answered `duplicate`, and visibility scoped per person. On top of
/// that it can misbehave in the specific ways a real network does, so a test
/// can prove what the client does when an answer is lost, when an answer is
/// about a different operation, and when a cursor does not move.
library;

import 'package:gempire_sync/gempire_sync.dart';

class FakeServer implements SyncTransport {
  FakeServer({List<Map<String, dynamic>>? tasks, this.pageSize = 100}) {
    for (final task in tasks ?? defaultTasks) {
      rows['task']![('${task['task_id']}')] = Map<String, dynamic>.from(task);
      versions['${task['task_id']}'] = 1;
      visible.add('${task['task_id']}');
    }
  }

  static final defaultTasks = [
    {'task_id': 1, 'title': 'Script', 'description': '30s winter script', 'status': 'Task'},
    {'task_id': 2, 'title': 'Carousel', 'description': 'five product shots', 'status': 'Task'},
  ];

  final Map<String, Map<String, Map<String, dynamic>>> rows = {
    'employee': {},
    'client': {},
    'service': {},
    'project': {},
    'monthly_plan': {},
    'workflow': {},
    'stage': {},
    'task': {},
    'notification': {},
  };
  final Map<String, int> versions = {};
  final Set<String> visible = {};
  final Set<String> seenOperations = {};

  /// How many times each operation id actually changed a row. A replay must
  /// never push this above one.
  final Map<String, int> applications = {};

  /// Every operation id the client sent, in order, including repeats.
  final List<String> received = [];

  bool online = true;

  /// Pages to hand out per `changes` call. Below the row count this makes the
  /// client page, which is what exercises the cursor.
  int pageSize;

  /// When true, `changes` always offers the same next cursor, so a client that
  /// follows a cursor without checking it moves would loop forever.
  bool stuckCursor = false;

  /// When true, the write is applied and then the answer is lost on the way
  /// back, the way a dropped connection looks to the client.
  bool loseAnswerAfterApplying = false;

  /// Rewrites the answer the client gets, so a test can hand it a `duplicate`
  /// with no row in it, an answer about a different operation, or no answer at
  /// all (returning null drops it from the response).
  MutationOutcome? Function(OutboxOp op, MutationOutcome real)? rewriteOutcome;

  int changesCalls = 0;

  @override
  Future<bool> ping() async => online;

  @override
  Future<Capabilities> capabilities() async => const Capabilities(
        protocolVersion: 2,
        pullTypes: [
          'employee',
          'client',
          'service',
          'project',
          'monthly_plan',
          'workflow',
          'stage',
          'task',
          'notification',
        ],
        mutations: [
          MutationType(entityType: 'task', action: 'update'),
          MutationType(entityType: 'task', action: 'transition'),
          MutationType(entityType: 'notification', action: 'read'),
          MutationType(entityType: 'task_comment', action: 'create'),
        ],
      );

  @override
  Future<ChangePage> changes({required String entityType, String? cursor, int limit = 100}) async {
    if (!online) throw SyncCallException('offline');
    changesCalls++;
    final all = <ChangeItem>[];
    for (final entry in (rows[entityType] ?? {}).entries) {
      if (entityType == 'task' && !visible.contains(entry.key)) continue;
      all.add(ChangeItem(
        entityType: entityType,
        entityId: entry.key,
        version: versions[entry.key],
        updatedAt: DateTime.now().toUtc().toIso8601String(),
        changeKind: 'updated',
        data: Map<String, dynamic>.from(entry.value),
      ));
    }
    var start = int.tryParse(cursor ?? '') ?? 0;
    if (start > all.length) start = all.length;
    final end = (start + pageSize) < all.length ? start + pageSize : all.length;
    final page = all.sublist(start, end);
    if (stuckCursor) {
      return ChangePage(items: page, nextCursor: '$start');
    }
    return ChangePage(items: page, nextCursor: end < all.length ? '$end' : null);
  }

  @override
  Future<List<MutationOutcome>> mutate(List<OutboxOp> ops) async {
    final out = <MutationOutcome>[];
    for (final op in ops) {
      received.add(op.operationId);
      final real = _apply(op);
      if (loseAnswerAfterApplying) {
        throw SyncCallException('connection closed while the answer was on its way');
      }
      final answer = rewriteOutcome == null ? real : rewriteOutcome!(op, real);
      if (answer != null) out.add(answer);
    }
    return out;
  }

  MutationOutcome _apply(OutboxOp op) {
    if (seenOperations.contains(op.operationId)) {
      return MutationOutcome(operationId: op.operationId, status: 'duplicate');
    }
    final row = rows[op.entityType]?[op.entityId];
    if (row == null || (op.entityType == 'task' && !visible.contains(op.entityId))) {
      seenOperations.add(op.operationId);
      return MutationOutcome(
        operationId: op.operationId,
        status: 'rejected',
        error: {'code': 'not_found', 'message': 'Task not found.'},
      );
    }
    final changes = ((op.payload['changes'] as Map?) ?? const {}).cast<String, dynamic>();
    final base = ((op.payload['base_values'] as Map?) ?? const {}).cast<String, dynamic>();
    final conflicts = <String>[];
    final toApply = <String, dynamic>{};
    for (final entry in changes.entries) {
      final current = row[entry.key];
      if (current == entry.value) continue; // already there
      if (base.containsKey(entry.key) && current == base[entry.key]) {
        toApply[entry.key] = entry.value;
      } else {
        conflicts.add(entry.key);
      }
    }
    if (conflicts.isNotEmpty) {
      seenOperations.add(op.operationId);
      return MutationOutcome(
        operationId: op.operationId,
        status: 'conflict',
        serverVersion: versions[op.entityId],
        data: Map<String, dynamic>.from(row),
        error: {
          'code': 'version_conflict',
          'message': 'The record changed on the server.',
          'conflicting_fields': conflicts,
        },
      );
    }
    seenOperations.add(op.operationId);
    if (toApply.isEmpty) {
      return MutationOutcome(
        operationId: op.operationId,
        status: 'applied',
        serverVersion: versions[op.entityId],
        data: Map<String, dynamic>.from(row),
      );
    }
    row.addAll(toApply);
    versions[op.entityId] = (versions[op.entityId] ?? 1) + 1;
    applications[op.operationId] = (applications[op.operationId] ?? 0) + 1;
    return MutationOutcome(
      operationId: op.operationId,
      status: 'applied',
      serverVersion: versions[op.entityId],
      data: Map<String, dynamic>.from(row),
    );
  }

  @override
  Future<Map<String, dynamic>> post(String path, Map<String, dynamic> body) async {
    if (!online) throw SyncCallException('offline');
    directCalls.add('$path $body');
    return {'ok': true};
  }

  final List<String> directCalls = [];

  void serverSideEdit(String id, Map<String, dynamic> changes) {
    rows['task']![id]!.addAll(changes);
    versions[id] = (versions[id] ?? 1) + 1;
  }
}
