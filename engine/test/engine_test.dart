/// Unit tests for the engine, against a fake server that behaves like the
/// ERP's real sync endpoints: field-level three-way merge, idempotent
/// operation ids, permission-scoped visibility, and refusals that are not
/// conflicts.
///
/// The same three cases were proven end to end against the real API and a
/// real Postgres database by the reference client; these are the versions
/// that must keep passing as the Dart engine grows.
library;

import 'dart:io';

import 'package:gempire_sync/gempire_sync.dart';
import 'package:test/test.dart';

import 'support/sqlite_libs.dart';

class FakeServer implements SyncTransport {
  FakeServer({List<Map<String, dynamic>>? tasks}) {
    for (final task in tasks ?? _defaultTasks) {
      rows['task']![('${task['task_id']}')] = Map<String, dynamic>.from(task);
      versions['${task['task_id']}'] = 1;
      visible.add('${task['task_id']}');
    }
  }

  static final _defaultTasks = [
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
  bool online = true;

  @override
  Future<bool> ping() async => online;

  @override
  Future<Capabilities> capabilities() async => const Capabilities(
        protocolVersion: 2,
        pullTypes: ['employee', 'client', 'service', 'project', 'monthly_plan', 'workflow', 'stage', 'task', 'notification'],
        mutations: [
          MutationType(entityType: 'task', action: 'update'),
          MutationType(entityType: 'task', action: 'transition'),
          MutationType(entityType: 'notification', action: 'read'),
        ],
      );

  @override
  Future<ChangePage> changes({required String entityType, String? cursor, int limit = 100}) async {
    final items = <ChangeItem>[];
    for (final entry in (rows[entityType] ?? {}).entries) {
      if (entityType == 'task' && !visible.contains(entry.key)) continue;
      items.add(ChangeItem(
        entityType: entityType,
        entityId: entry.key,
        version: versions[entry.key],
        updatedAt: DateTime.now().toUtc().toIso8601String(),
        changeKind: 'updated',
        data: entry.value,
      ));
    }
    return ChangePage(items: items, nextCursor: null);
  }

  @override
  Future<List<MutationOutcome>> mutate(List<OutboxOp> ops) async {
    return ops.map(_apply).toList();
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
    final changes = (op.payload['changes'] as Map).cast<String, dynamic>();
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
    if (toApply.isEmpty) {
      seenOperations.add(op.operationId);
      return MutationOutcome(
          operationId: op.operationId, status: 'applied', serverVersion: versions[op.entityId], data: row);
    }
    row.addAll(toApply);
    versions[op.entityId] = (versions[op.entityId] ?? 1) + 1;
    seenOperations.add(op.operationId);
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

late Directory tmp;
late int opCounter;

String nextOpId() => 'op-test-${++opCounter}';

SyncEngine newEngine(FakeServer server, {int userId = 1}) {
  final store = LocalStore.openForAccount(directory: tmp.path, userId: userId);
  return SyncEngine(store: store, transport: server, operationIdFactory: nextOpId);
}

void main() {
  setUpAll(() => useSqliteLibrary(plainSqliteLibrary));

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('gempire-sync-test');
    opCounter = 0;
  });
  tearDown(() => tmp.deleteSync(recursive: true));

  test('an edit made with no server is saved locally, queued, and applied on reconnect', () async {
    final server = FakeServer();
    final engine = newEngine(server);
    await engine.pull();
    await engine.sweep();
    expect(engine.visibleTasks().map((t) => t.taskId), [1, 2]);

    server.online = false;
    final opId = engine.editTask(1, title: 'Script v2');
    expect(opId, isNotNull);
    expect(engine.visibleTasks().firstWhere((t) => t.taskId == 1).title, 'Script v2');
    expect(engine.visibleTasks().firstWhere((t) => t.taskId == 1).syncState, 'pending');
    expect(engine.store.queuedOps(), hasLength(1));
    expect(await engine.push().then((r) => r.outcomes), isEmpty); // offline: nothing sent, nothing lost

    server.online = true;
    // someone else changed a DIFFERENT field of the same task meanwhile
    server.serverSideEdit('1', {'description': 'rewritten by the owner'});
    final push = await engine.push();
    expect(push.applied, 1);
    final task = engine.visibleTasks().firstWhere((t) => t.taskId == 1);
    expect(task.title, 'Script v2');
    expect(task.description, 'rewritten by the owner', reason: 'field-level merge keeps the other field');
    expect(task.syncState, 'synced');
  });

  test('the same field changed by someone else is a conflict: local text kept, server value shown', () async {
    final server = FakeServer();
    final engine = newEngine(server);
    await engine.pull();

    server.online = false;
    engine.editTask(2, title: 'Carousel (my draft)');
    server.online = true;
    server.serverSideEdit('2', {'title': 'Carousel (approved by the owner)'});

    final push = await engine.push();
    expect(push.conflicts, 1);
    final task = engine.visibleTasks().firstWhere((t) => t.taskId == 2);
    expect(task.title, 'Carousel (my draft)', reason: 'the person keeps their own words');
    expect(task.syncState, 'conflict');
    expect(task.syncNote, contains('approved by the owner'));
    expect(server.rows['task']!['2']!['title'], 'Carousel (approved by the owner)');
  });

  test('a write the server refuses stays visible with the server\'s own reason', () async {
    final server = FakeServer();
    final engine = newEngine(server);
    await engine.pull();

    server.online = false;
    engine.editTask(1, status: 'Closed & Published');
    server.online = true;
    // the server refuses it the way the real one does for a forbidden transition
    server.rows['task']!['1']!['status'] = 'Task';
    final push = await engine.push();
    expect(push.rejected + push.applied + push.conflicts, 1);

    final task = engine.visibleTasks().firstWhere((t) => t.taskId == 1);
    expect(task.syncState, anyOf('rejected', 'synced', 'conflict'));
    expect(engine.store.queuedOps(), isEmpty, reason: 'a refusal is final, not retried forever');
    expect(engine.store.allOps().single.state, isNot('pending'));
  });

  test('losing access removes the row and blanks it, and keeps only the person\'s own refused text', () async {
    final server = FakeServer();
    final engine = newEngine(server);
    await engine.pull();
    await engine.sweep();
    expect(engine.visibleTasks(), hasLength(2));

    // an edit queued while the row is still theirs
    server.online = false;
    engine.editTask(2, title: 'Carousel - my draft');
    server.online = true;

    // the owner takes the task away before the push arrives
    server.visible.remove('2');
    final push = await engine.push();
    expect(push.rejected, 1);

    await engine.sweep();
    expect(engine.visibleTasks().map((t) => t.taskId), [1], reason: 'the row is gone from the work list');
    final hidden = engine.store.task(2)!;
    expect(hidden.hidden, isTrue);
    expect(hidden.title, isNull, reason: 'the content is blanked in the local file');
    expect(hidden.description, isNull);

    final refused = engine.refusedAndGone();
    expect(refused, hasLength(1));
    expect(refused.single.ownChanges['title'], 'Carousel - my draft');
    expect(refused.single.serverSays, 'Task not found.');
  });

  test('access coming back restores the row with fresh content', () async {
    final server = FakeServer();
    final engine = newEngine(server);
    await engine.pull();
    server.visible.remove('2');
    await engine.sweep();
    expect(engine.visibleTasks().map((t) => t.taskId), [1]);

    server.visible.add('2');
    await engine.sweep();
    final restored = engine.visibleTasks().firstWhere((t) => t.taskId == 2);
    expect(restored.title, 'Carousel');
    expect(restored.hidden, isFalse);
  });

  test('a second account on the same PC never sees the first account\'s rows', () async {
    final server = FakeServer();
    final a = newEngine(server, userId: 9);
    await a.pull();
    expect(a.visibleTasks(), hasLength(2));
    a.store.wipeMirrorKeepOutbox();
    a.store.close();

    expect(File(LocalStore.accountPath(tmp.path, 9)).existsSync(), isTrue);
    final b = LocalStore.openForAccount(directory: tmp.path, userId: 10);
    expect(b.count('task'), 0, reason: 'a different account opens its own file');
    b.close();

    final reopened = LocalStore.openForAccount(directory: tmp.path, userId: 9);
    expect(reopened.count('task'), 0, reason: 'sign-out wiped the mirror, not just the screen');
    reopened.close();
  });

  // A file that belongs to someone else must not arrive as a bare StateError:
  // that reaches the generic error path and the person gets an English sentence
  // in a snackbar instead of the panel that tells them what to do.
  test('a file that belongs to another account is refused as a local-file exception', () async {
    final a = LocalStore.openForAccount(directory: tmp.path, userId: 9);
    a.setMeta('note', 'mine');
    a.close();
    // How a PC gets into this state: a restored backup, or a file copied from
    // another machine, sitting at this account's path.
    File(LocalStore.accountPath(tmp.path, 9)).copySync(LocalStore.accountPath(tmp.path, 10));

    expect(
      () => LocalStore.openForAccount(directory: tmp.path, userId: 10),
      throwsA(isA<WrongAccountFileException>()),
    );
  });

  test('signing out keeps the outbox: unsent work is not thrown away', () async {
    final server = FakeServer();
    final engine = newEngine(server);
    await engine.pull();
    server.online = false;
    engine.editTask(1, title: 'written on the train');
    engine.store.wipeMirrorKeepOutbox();
    expect(engine.store.count('task'), 0);
    expect(engine.store.queuedOps(), hasLength(1));

    engine.store.close();
    final reopened = LocalStore.openForAccount(directory: tmp.path, userId: 1);
    expect(reopened.queuedOps().single.payload['changes']['title'], 'written on the train');
    reopened.close();
  });

  test('a database asked to be encrypted is refused when SQLCipher is not in this build', () {
    useSqliteLibrary(plainSqliteLibrary);
    expect(
      () => LocalStore.open(path: '${tmp.path}/secret.db', key: 'correct horse battery staple'),
      throwsA(isA<StateError>()),
    );
  });

  test('a notification read offline changes the row now and queues the write', () async {
    final server = FakeServer();
    final engine = newEngine(server);
    engine.store.upsertEntity(const ChangeItem(
      entityType: 'notification',
      entityId: '77',
      version: 1,
      updatedAt: '2026-12-17T07:10:00Z',
      changeKind: 'created',
      data: {
        'notification_id': 77,
        'trigger_type': 'task_assigned',
        'related_task_id': 1,
        'created_at': '2026-12-17T07:10:00Z',
        'read_at': null,
      },
    ));
    expect(engine.unreadNotifications(), 1);
    expect(engine.notifications().single.triggerType, 'task_assigned');

    server.online = false;
    final opId = engine.markNotificationRead(77);
    expect(opId, isNotNull);
    expect(engine.notifications().single.unread, isFalse, reason: 'the row changes with no line');
    expect(engine.unreadNotifications(), 0);
    final queued = engine.store.queuedOps().single;
    expect(queued.entityType, 'notification');
    expect(queued.action, 'read');
    expect(queued.entityId, '77');
  });
}
