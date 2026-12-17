/// The five guarantees of this engine, each one proven against a server that
/// misbehaves in the ways a real network does.
///
///   1. Nothing the person typed is lost: a write that fails stays visible
///      with its reason and is never marked sent.
///   2. A replay never duplicates: the operation id is the guarantee, under a
///      lost answer, an app kill, and a re-send.
///   3. A merge never silently discards someone else's edit, and never
///      presents a refused edit as sent.
///   4. Access changes are honest: losing access blanks the record, and it
///      comes back with fresh content when it returns.
///   5. Two accounts on one machine never see each other's data, and signing
///      out wipes the mirror while keeping the queue.
library;

import 'dart:io';

import 'package:gempire_sync/gempire_sync.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:test/test.dart';

import 'support/fake_server.dart';
import 'support/sqlite_libs.dart';

late Directory tmp;
late int opCounter;

String nextOpId() => 'op-test-${++opCounter}';

/// One account, one open file, with readable operation ids for the assertions.
SyncEngine openEngine(FakeServer server, {int userId = 1}) {
  final store = LocalStore.openForAccount(directory: tmp.path, userId: userId);
  return SyncEngine(store: store, transport: server, operationIdFactory: nextOpId);
}

/// The same, with the engine's own operation ids. Used where the id itself is
/// under test - the disk-full cases, because allocating an id must not need a
/// write, and a test-injected factory would hide that.
SyncEngine openEngineWithRealIds(FakeServer server, {int userId = 1}) {
  final store = LocalStore.openForAccount(directory: tmp.path, userId: userId);
  return SyncEngine(store: store, transport: server);
}

void main() {
  setUpAll(() => useSqliteLibrary(plainSqliteLibrary));

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('gempire-hardening');
    opCounter = 0;
  });
  tearDown(() => tmp.deleteSync(recursive: true));

  group('nothing typed is lost', () {
    test('two edits of the same field offline both land, and neither is refused', () async {
      final server = FakeServer();
      final engine = openEngine(server);
      await engine.pull();

      server.online = false;
      engine.editTask(1, title: 'Script v2');
      engine.editTask(1, title: 'Script v3 - final');
      expect(engine.store.queuedOps(), hasLength(2));
      expect(engine.visibleTasks().firstWhere((t) => t.taskId == 1).title, 'Script v3 - final');

      server.online = true;
      final push = await engine.push();
      expect(push.applied, 2, reason: 'the second edit is not a conflict with the first');
      expect(push.conflicts, 0);
      expect(server.rows['task']!['1']!['title'], 'Script v3 - final');
      final task = engine.visibleTasks().firstWhere((t) => t.taskId == 1);
      expect(task.title, 'Script v3 - final');
      expect(task.syncState, 'synced');
    });

    test('the second write bases each field on what the first will leave there', () async {
      final server = FakeServer();
      final engine = openEngine(server);
      await engine.pull();

      server.online = false;
      engine.editTask(1, title: 'draft A');
      engine.editTask(1, title: 'draft B', description: 'new brief');
      final ops = engine.store.queuedOps();
      expect(ops, hasLength(2));
      expect((ops[0].payload['base_values'] as Map)['title'], 'Script');
      expect((ops[1].payload['base_values'] as Map)['title'], 'draft A',
          reason: 'the base is the value the server will hold when this write runs');
      expect((ops[1].payload['base_values'] as Map)['description'], '30s winter script');
    });

    test('a write the network could not deliver stays queued, visible, and says why', () async {
      final server = FakeServer();
      final engine = openEngine(server);
      await engine.pull();

      server.online = false;
      engine.editTask(1, title: 'written on the train');
      server.online = true;
      server.loseAnswerAfterApplying = true;

      final push = await engine.push();
      expect(push.outcomes, isEmpty);
      final op = engine.store.queuedOps().single;
      expect(op.state, 'pending', reason: 'a lost answer is not an answer');
      expect(op.attempts, 1);
      expect(op.lastError, contains('connection closed'));
      final task = engine.visibleTasks().firstWhere((t) => t.taskId == 1);
      expect(task.title, 'written on the train');
      expect(task.syncState, 'pending');
    });

    test('an answer about a different operation is never recorded against this one', () async {
      final server = FakeServer();
      final engine = openEngine(server);
      await engine.pull();

      server.online = false;
      engine.editTask(1, title: 'mine');
      server.online = true;
      server.rewriteOutcome = (op, real) => MutationOutcome(operationId: 'op-someone-else', status: 'applied');

      await engine.push();
      final op = engine.store.queuedOps().single;
      expect(op.state, 'pending', reason: 'nothing was marked sent on somebody else\'s answer');
      expect(op.lastError, contains('different write'));
      expect(engine.visibleTasks().firstWhere((t) => t.taskId == 1).syncState, 'pending');
    });

    test('an empty answer for a write keeps it queued instead of calling it sent', () async {
      final server = FakeServer();
      final engine = openEngine(server);
      await engine.pull();

      server.online = false;
      engine.editTask(1, title: 'mine');
      server.online = true;
      // The response carries no answer for this write at all.
      server.rewriteOutcome = (op, real) => null;
      await engine.push();
      final op = engine.store.queuedOps().single;
      expect(op.state, 'pending');
      expect(op.lastError, contains('did not answer'));
    });

    test('an answer that says applied but does not contain the change keeps the person\'s words', () async {
      final server = FakeServer();
      final engine = openEngine(server);
      await engine.pull();

      server.online = false;
      engine.editTask(1, title: 'Script v2');
      server.online = true;
      // A server that says it applied the write and hands back the row it had
      // before, without the change in it.
      final staleRow = Map<String, dynamic>.from(server.rows['task']!['1']!);
      server.rewriteOutcome = (op, real) => MutationOutcome(
            operationId: op.operationId,
            status: 'applied',
            serverVersion: 2,
            data: staleRow,
          );
      final push = await engine.push();
      expect(push.applied, 1);
      expect(engine.visibleTasks().firstWhere((t) => t.taskId == 1).title, 'Script v2',
          reason: 'an answer is not proof that the row shows it');
      expect(engine.store.allOps().single.confirmed, isFalse);

      // The next pull brings the row the server actually holds now.
      server.rewriteOutcome = null;
      server.rows['task']!['1']!['title'] = 'Script v2';
      server.versions['1'] = 3;
      await engine.pull();
      final task = engine.visibleTasks().firstWhere((t) => t.taskId == 1);
      expect(task.title, 'Script v2');
      expect(task.syncState, 'synced');
      expect(engine.store.allOps().single.confirmed, isTrue, reason: 'the server copy now carries it');
    });

    test('an edit that changes nothing queues nothing', () async {
      final server = FakeServer();
      final engine = openEngine(server);
      await engine.pull();
      final receipt = engine.editTask(1, title: 'Script');
      expect(receipt.operationId, isNull);
      expect(receipt.nothingToDo, isTrue);
      expect(engine.store.allOps(), isEmpty);
    });
  });

  group('a replay never duplicates', () {
    test('a lost answer, then a re-send, applies the write exactly once', () async {
      final server = FakeServer();
      final engine = openEngine(server);
      await engine.pull();

      server.online = false;
      final opId = engine.editTask(1, title: 'Script v2').operationId;
      server.online = true;
      server.loseAnswerAfterApplying = true;
      await engine.push();
      expect(engine.store.queuedOps(), hasLength(1), reason: 'still waiting for a real answer');

      server.loseAnswerAfterApplying = false;
      final second = await engine.push();
      expect(second.outcomes.single.status, 'duplicate');
      expect(server.applications[opId!], 1, reason: 'the server ran the write once, not twice');
      expect(server.received, [opId, opId], reason: 'the same operation id went twice');
      final task = engine.visibleTasks().firstWhere((t) => t.taskId == 1);
      expect(task.title, 'Script v2', reason: 'the person keeps their words after a duplicate');
      expect(task.syncState, 'synced');
      expect(engine.store.queuedOps(), isEmpty);
    });

    test('an app kill between queueing and sending does not lose or double the write', () async {
      final server = FakeServer();
      final first = openEngine(server);
      await first.pull();
      server.online = false;
      final opId = first.editTask(1, title: 'typed before the crash').operationId;
      first.store.close(); // the process dies here

      server.online = true;
      final second = openEngine(server);
      final push = await second.push();
      expect(push.applied, 1);
      expect(second.store.allOps().single.operationId, opId);
      expect(server.applications[opId!], 1);
      expect(second.store.queuedOps(), isEmpty);
      second.store.close();
    });

    test('an app kill after the server applied but before the answer arrived still applies once', () async {
      final server = FakeServer();
      final first = openEngine(server);
      await first.pull();
      server.online = false;
      final opId = first.editTask(1, title: 'only once').operationId;
      server.online = true;
      server.loseAnswerAfterApplying = true;
      await first.push();
      first.store.close(); // killed with the answer in flight

      server.loseAnswerAfterApplying = false;
      final second = openEngine(server);
      final push = await second.push();
      expect(push.outcomes.single.status, 'duplicate');
      expect(server.applications[opId!], 1);
      expect(server.rows['task']!['1']!['title'], 'only once');
      second.store.close();
    });

    test('operation ids never repeat, including across a restart', () async {
      final server = FakeServer();
      final first = SyncEngine(
        store: LocalStore.openForAccount(directory: tmp.path, userId: 1),
        transport: server,
      );
      await first.pull();
      final a = first.editTask(1, title: 'a').operationId;
      final b = first.editTask(1, title: 'b').operationId;
      first.store.close();

      final second = SyncEngine(
        store: LocalStore.openForAccount(directory: tmp.path, userId: 1),
        transport: server,
      );
      final c = second.editTask(1, title: 'c').operationId;
      expect({a, b, c}, hasLength(3));
      expect(a, startsWith('op-'));
      second.store.close();
    });
  });

  group('a merge never discards someone else\'s edit', () {
    test('a refused field stays the person\'s, and a later pull still moves the other fields', () async {
      final server = FakeServer();
      final engine = openEngine(server);
      await engine.pull();

      server.online = false;
      engine.editTask(2, title: 'Carousel (my draft)');
      server.online = true;
      server.serverSideEdit('2', {'title': 'Carousel (approved by the owner)'});

      final push = await engine.push();
      expect(push.conflicts, 1);

      // The owner also rewrote the description, and that pull arrives next.
      server.serverSideEdit('2', {'description': 'rewritten by the owner'});
      await engine.pull();

      final task = engine.visibleTasks().firstWhere((t) => t.taskId == 2);
      expect(task.title, 'Carousel (my draft)', reason: 'their own words are not overwritten');
      expect(task.description, 'rewritten by the owner',
          reason: 'the server\'s other fields still reach the person');
      expect(task.syncState, 'conflict');
      expect(task.syncNote, contains('approved by the owner'), reason: 'the server value is shown beside it');
      expect(server.rows['task']!['2']!['title'], 'Carousel (approved by the owner)',
          reason: 'the client never sends its own copy back over the server\'s');
    });

    test('a field the person did not touch is never clobbered by their own queued edit', () async {
      final server = FakeServer();
      final engine = openEngine(server);
      await engine.pull();

      server.online = false;
      engine.editTask(1, description: 'my brief');
      server.online = true;
      server.serverSideEdit('1', {'title': 'renamed by the owner'});

      final push = await engine.push();
      expect(push.applied, 1);
      expect(server.rows['task']!['1']!['title'], 'renamed by the owner');
      expect(server.rows['task']!['1']!['description'], 'my brief');
      final task = engine.visibleTasks().firstWhere((t) => t.taskId == 1);
      expect(task.title, 'renamed by the owner');
      expect(task.description, 'my brief');
    });

    test('a refused write is never marked sent and is not retried forever', () async {
      final server = FakeServer();
      final engine = openEngine(server);
      await engine.pull();
      server.visible.remove('2');

      server.online = false;
      engine.editTask(2, title: 'gone');
      server.online = true;
      final push = await engine.push();
      expect(push.rejected, 1);
      expect(engine.store.queuedOps(), isEmpty, reason: 'a refusal is final');
      expect(engine.store.allOps().single.state, 'rejected');
      expect(engine.store.allOps().single.lastError, contains('Task not found.'));
    });
  });

  group('access changes are honest', () {
    test('losing access blanks every piece of content in the file, not just the title', () async {
      final server = FakeServer(tasks: [
        {
          'task_id': 5,
          'title': 'Confidential rebrand',
          'description': 'the whole brief',
          'status': 'In Progress',
          'due_date': '2026-12-20',
          'performer_user_id': 42,
          'project_id': 7,
          'workflow_stage_instance_id': 9,
        },
      ]);
      final engine = openEngine(server);
      await engine.pull();
      await engine.sweep();
      expect(engine.visibleTasks(), hasLength(1));

      server.visible.remove('5');
      await engine.sweep();

      expect(engine.visibleTasks(), isEmpty);
      final raw = engine.store.count('task', where: "hidden = 0");
      expect(raw, 0);
      for (final column in [
        'title',
        'description',
        'status',
        'due_date',
        'performer_user_id',
        'project_id',
        'stage_id',
        'server_data',
        'sync_note',
      ]) {
        expect(engine.store.count('task', where: '$column IS NOT NULL'), 0,
            reason: '$column must be blanked in the file itself');
      }
      expect(engine.store.count('entity', where: "entity_type = 'task' AND data IS NOT NULL"), 0);
      expect(engine.store.count('entity', where: "entity_type = 'task' AND server_data IS NOT NULL"), 0);
    });

    test('the person\'s own refused words about a record they lost are still shown to them', () async {
      final server = FakeServer();
      final engine = openEngine(server);
      await engine.pull();
      await engine.sweep();

      server.online = false;
      engine.editTask(2, title: 'Carousel - my draft');
      server.online = true;
      server.visible.remove('2');
      await engine.push();
      await engine.sweep();

      expect(engine.visibleTasks().map((t) => t.taskId), [1]);
      final refused = engine.refusedAndGone();
      expect(refused, hasLength(1));
      expect(refused.single.entityId, 2);
      expect(refused.single.ownChanges['title'], 'Carousel - my draft');
      expect(refused.single.serverSays, 'Task not found.');
    });

    test('refused words survive a sign-out that emptied the mirror', () async {
      final server = FakeServer();
      final engine = openEngine(server);
      await engine.pull();
      server.online = false;
      engine.editTask(2, title: 'Carousel - my draft');
      server.online = true;
      server.visible.remove('2');
      await engine.push();
      await engine.sweep();

      engine.store.wipeMirrorKeepOutbox();
      expect(engine.store.count('task'), 0);
      final refused = engine.refusedAndGone();
      expect(refused, hasLength(1), reason: 'the words live in the outbox, not in the mirror');
      expect(refused.single.ownChanges['title'], 'Carousel - my draft');
    });

    test('access coming back restores the server content with the person\'s own queued edit over it', () async {
      final server = FakeServer();
      final engine = openEngine(server);
      await engine.pull();
      await engine.sweep();

      server.online = false;
      engine.editTask(2, description: 'my new brief');
      expect(engine.visibleTasks().map((t) => t.taskId), [1, 2], reason: 'still theirs while it waits');
      server.online = true;
      server.visible.remove('2');
      await engine.sweep();
      expect(engine.visibleTasks().map((t) => t.taskId), [1]);

      server.visible.add('2');
      server.serverSideEdit('2', {'title': 'Carousel v2'});
      await engine.sweep();

      final restored = engine.visibleTasks().firstWhere((t) => t.taskId == 2);
      expect(restored.hidden, isFalse);
      expect(restored.title, 'Carousel v2', reason: 'fresh content, not a blank row');
      expect(restored.description, 'my new brief', reason: 'their unsent words are still theirs');
      expect(restored.syncState, 'pending');
    });

    test('a delete in the feed blanks the record at once, without waiting for a sweep', () async {
      final server = FakeServer();
      final engine = openEngine(server);
      await engine.pull();
      engine.store.upsertEntity(const ChangeItem(
        entityType: 'task',
        entityId: '1',
        version: 3,
        updatedAt: '2026-12-17T09:00:00Z',
        changeKind: 'deleted',
        data: null,
      ));
      expect(engine.visibleTasks().map((t) => t.taskId), [2]);
      expect(engine.store.task(1)!.hidden, isTrue);
      expect(engine.store.task(1)!.title, isNull);
    });

    test('a pull that arrives before the push does not undo a read made offline', () async {
      final server = FakeServer();
      final engine = openEngine(server);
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
      server.rows['notification']!['77'] = {
        'notification_id': 77,
        'trigger_type': 'task_assigned',
        'related_task_id': 1,
        'created_at': '2026-12-17T07:10:00Z',
        'read_at': null,
      };
      server.versions['77'] = 1;

      server.online = false;
      engine.markNotificationRead(77);
      expect(engine.unreadNotifications(), 0);

      server.online = true;
      await engine.pull();
      expect(engine.unreadNotifications(), 0, reason: 'the server has not heard about it yet, but it is read here');
    });
  });

  group('two accounts, and signing out', () {
    test('signing out keeps the queue and clears the cursors, so the mirror refills', () async {
      final server = FakeServer()..pageSize = 1;
      final engine = openEngine(server);
      await engine.pull();
      expect(engine.visibleTasks(), hasLength(2));
      expect(engine.store.meta('cursor:task'), isNotNull);

      server.online = false;
      engine.editTask(1, title: 'written before signing out');
      engine.store.wipeMirrorKeepOutbox();
      expect(engine.store.count('task'), 0);
      expect(engine.store.queuedOps(), hasLength(1));
      expect(engine.store.meta('cursor:task'), isNull,
          reason: 'a cursor left behind would tell the next pull the mirror is already full');
      expect(engine.store.fileSchemaVersion, LocalStore.schemaVersion,
          reason: 'the stamp is about the file, not about the person signing out');

      server.online = true;
      await engine.pull();
      expect(engine.visibleTasks(), hasLength(2), reason: 'the mirror comes back');
      expect(engine.store.queuedOps().single.payload['changes']['title'], 'written before signing out');
    });

    test('a file that belongs to another account is refused, even by name', () async {
      final server = FakeServer();
      final first = openEngine(server, userId: 9);
      await first.pull();
      expect(first.visibleTasks(), hasLength(2));
      first.store.close();

      File(LocalStore.accountPath(tmp.path, 9))
          .copySync(LocalStore.accountPath(tmp.path, 10));

      // A local-file exception, not a bare StateError: the gate turns this
      // one into the panel that says what to do, and a StateError would reach
      // the generic error path as an English sentence in a snackbar.
      expect(
        () => LocalStore.openForAccount(directory: tmp.path, userId: 10),
        throwsA(isA<WrongAccountFileException>()),
        reason: 'account 10 must not open a copy of account 9\'s file',
      );
    });

    test('each account keeps its own queue', () async {
      final server = FakeServer();
      final a = openEngine(server, userId: 3);
      await a.pull();
      server.online = false;
      a.editTask(1, title: 'account three');
      a.store.close();

      final b = LocalStore.openForAccount(directory: tmp.path, userId: 4);
      expect(b.allOps(), isEmpty);
      b.close();

      final reopened = LocalStore.openForAccount(directory: tmp.path, userId: 3);
      expect(reopened.allOps().single.payload['changes']['title'], 'account three');
      reopened.close();
    });
  });

  group('an installed copy upgrading', () {
    test('a file written by the previous build opens, keeps its rows, and does not re-overlay old writes', () {
      final path = '${tmp.path}/client-7.db';
      final raw = sqlite3.open(path);
      raw.execute('CREATE TABLE meta(key TEXT PRIMARY KEY, value TEXT)');
      raw.execute('CREATE TABLE entity(entity_type TEXT NOT NULL, entity_id TEXT NOT NULL, '
          'version INTEGER, updated_at TEXT, data TEXT, hidden INTEGER NOT NULL DEFAULT 0, '
          'PRIMARY KEY(entity_type, entity_id))');
      raw.execute('CREATE TABLE task(task_id INTEGER PRIMARY KEY, title TEXT, description TEXT, status TEXT, '
          'due_date TEXT, performer_user_id INTEGER, project_id INTEGER, stage_id INTEGER, server_version INTEGER, '
          "sync_state TEXT NOT NULL DEFAULT 'synced', sync_note TEXT, server_data TEXT, local_updated_at TEXT, "
          'hidden INTEGER NOT NULL DEFAULT 0)');
      raw.execute('CREATE TABLE outbox(op_id TEXT PRIMARY KEY, entity_type TEXT, entity_id TEXT, action TEXT, '
          'payload TEXT, base_version INTEGER, state TEXT NOT NULL DEFAULT \'pending\', '
          'attempts INTEGER NOT NULL DEFAULT 0, last_error TEXT, server_response TEXT, created_at TEXT)');
      raw.execute("INSERT INTO task(task_id, title, description, status, sync_state) "
          "VALUES(9, 'old title', 'old brief', 'Task', 'synced')");
      raw.execute("INSERT INTO outbox(op_id, entity_type, entity_id, action, payload, base_version, state, "
          "attempts, created_at) VALUES('op-old-1','task','9','update',"
          "'{\"changes\":{\"title\":\"typed before the upgrade\"},\"base_values\":{\"title\":\"old title\"}}',"
          "1,'applied',1,'2026-12-01T10:00:00Z')");
      raw.dispose();

      final store = LocalStore.open(path: path);
      expect(store.fileSchemaVersion, LocalStore.schemaVersion,
          reason: 'the old file is stamped with the shape it now has');
      expect(store.count('outbox'), 1, reason: 'nothing in the queue is lost by upgrading');
      expect(store.task(9)!.title, 'old title',
          reason: 'a write the old build already got accepted is not laid over the row again');
      expect(store.allOps().single.confirmed, isTrue);
      store.close();
    });
  });

  group('a refusal has a way forward', () {
    test("taking the server's value drops the person's words and shows the server's", () async {
      final server = FakeServer();
      final engine = openEngine(server);
      await engine.pull();

      server.online = false;
      engine.editTask(2, title: 'Carousel (my draft)');
      server.online = true;
      server.serverSideEdit('2', {'title': 'Carousel (approved by the owner)'});
      await engine.push();
      expect(engine.refusedWritesFor(2), hasLength(1));
      expect(engine.visibleTasks().firstWhere((t) => t.taskId == 2).syncState, 'conflict');

      expect(engine.takeServerValue(2), 1);
      final task = engine.visibleTasks().firstWhere((t) => t.taskId == 2);
      expect(task.title, 'Carousel (approved by the owner)');
      expect(task.syncState, 'synced');
      expect(task.syncNote, isNull);
      expect(engine.refusedWritesFor(2), isEmpty);
      expect(engine.store.allOps(), isEmpty, reason: 'nothing is left in the queue pretending to wait');
    });

    test("taking the server's value when nothing was refused changes nothing", () async {
      final server = FakeServer();
      final engine = openEngine(server);
      await engine.pull();
      expect(engine.takeServerValue(1), 0);
      expect(engine.visibleTasks().firstWhere((t) => t.taskId == 1).title, 'Script');
      expect(engine.store.allOps(), isEmpty);
    });

    test('trying again sends the same words as a new operation, based on what the server holds now', () async {
      final server = FakeServer();
      final engine = openEngine(server);
      await engine.pull();

      server.online = false;
      final firstOp = engine.editTask(2, title: 'Carousel (my draft)', description: 'mine').operationId;
      server.online = true;
      server.serverSideEdit('2', {'title': 'Carousel (approved by the owner)'});
      await engine.push();
      expect(engine.refusedWritesFor(2), hasLength(1), reason: 'the whole write was refused');

      // The owner moves another field on while the refusal stands.
      server.serverSideEdit('2', {'description': 'rewritten by the owner'});
      await engine.pull();

      final retryOp = engine.retryRefused(2);
      expect(retryOp, isNotNull);
      expect(retryOp, isNot(firstOp),
          reason: 'a new operation id: the old one would be answered duplicate and nothing would run');
      final queued = engine.store.queuedOps().single;
      expect(queued.payload['changes'], {'title': 'Carousel (my draft)', 'description': 'mine'});
      expect((queued.payload['base_values'] as Map)['title'], 'Carousel (approved by the owner)',
          reason: 'the retry is based on what the server holds now');
      expect(engine.visibleTasks().firstWhere((t) => t.taskId == 2).syncState, 'pending');

      final push = await engine.push();
      expect(push.applied, 1);
      expect(server.rows['task']!['2']!['title'], 'Carousel (my draft)');
      expect(server.rows['task']!['2']!['description'], 'mine');
      final task = engine.visibleTasks().firstWhere((t) => t.taskId == 2);
      expect(task.title, 'Carousel (my draft)');
      expect(task.syncState, 'synced');
    });

    test('trying again on a record that is no longer theirs does nothing', () async {
      final server = FakeServer();
      final engine = openEngine(server);
      await engine.pull();
      server.online = false;
      engine.editTask(2, title: 'Carousel - my draft');
      server.online = true;
      server.visible.remove('2');
      await engine.push();
      await engine.sweep();

      expect(engine.retryRefused(2), isNull);
      expect(engine.refusedAndGone().single.ownChanges['title'], 'Carousel - my draft');
    });

    test('trying again when nothing was refused does nothing', () async {
      final server = FakeServer();
      final engine = openEngine(server);
      await engine.pull();
      expect(engine.retryRefused(1), isNull);
      expect(engine.store.allOps(), isEmpty);
    });

    test('a retry the server refuses again stays refused, with the server newest value', () async {
      final server = FakeServer();
      final engine = openEngine(server);
      await engine.pull();
      server.online = false;
      engine.editTask(2, title: 'my words');
      server.online = true;
      server.serverSideEdit('2', {'title': 'first change'});
      await engine.push();

      // The owner changes the same field again before the person tries again.
      server.serverSideEdit('2', {'title': 'second change'});
      expect(engine.retryRefused(2), isNotNull);
      final push = await engine.push();
      expect(push.conflicts, 1, reason: 'a retry is a real attempt, not a way round the merge');
      expect(server.rows['task']!['2']!['title'], 'second change');
      final task = engine.visibleTasks().firstWhere((t) => t.taskId == 2);
      expect(task.title, 'my words', reason: 'their words are still theirs to keep or drop');
      expect(task.syncState, 'conflict');
      expect(task.syncNote, contains('second change'));
    });
  });

  group('the queue order is the queue order', () {
    test('a clock that steps backwards cannot reorder the queue', () async {
      final server = FakeServer();
      final engine = openEngineWithRealIds(server);
      await engine.pull();

      server.online = false;
      final first = engine.editTask(1, title: 'النسخة الأولى').operationId;
      final second = engine.editTask(1, title: 'النسخة التانية (الأحدث)').operationId;
      // The clock steps back between the two writes, so the newer write
      // carries the earlier timestamp. Ordering by that text would replay the
      // older words last and leave the server holding them.
      final raw = sqlite3.open(engine.store.path);
      raw.execute("UPDATE outbox SET created_at = '2020-01-01T00:00:00Z' WHERE op_id = ?", [second]);
      raw.dispose();

      expect(engine.visibleTasks().firstWhere((t) => t.taskId == 1).title, 'النسخة التانية (الأحدث)',
          reason: 'the screen lays the words over the record in queue order too');

      server.online = true;
      final push = await engine.push();
      expect(push.applied, 2);
      expect(server.received, [first, second],
          reason: 'replayed in the order they were written, not by the clock');
      expect(server.rows['task']!['1']!['title'], 'النسخة التانية (الأحدث)',
          reason: 'the server must not end up holding the older text');
      final task = engine.visibleTasks().firstWhere((t) => t.taskId == 1);
      expect(task.title, 'النسخة التانية (الأحدث)');
      expect(task.syncState, 'synced');
    });

    test('the queue order survives a restart', () async {
      final server = FakeServer();
      final first = openEngineWithRealIds(server);
      await first.pull();
      server.online = false;
      final one = first.editTask(1, title: 'first').operationId;
      final two = first.editTask(1, title: 'second').operationId;
      first.store.close();

      server.online = true;
      final second = openEngineWithRealIds(server);
      final push = await second.push();
      expect(push.applied, 2);
      expect(server.received, [one, two]);
      expect(server.rows['task']!['1']!['title'], 'second');
      second.store.close();
    });
  });

  group('a full disk', () {
    /// Fills the queue's own table until no more rows fit, so the next queued
    /// write fails with SQLite's own "database or disk is full" - the same
    /// error a full disk produces.
    void fillDisk(LocalStore store) {
      store.debugMaxPageCount(store.debugPageCount() + 8);
      // Every table a write can touch has to be full, and full down to the
      // smallest row: a counter kept in `meta` is a few bytes, so a page with
      // room for one more tiny row is not a full disk.
      void untilFull(void Function(int i) write, String label) {
        var failures = 0;
        var i = 0;
        while (failures < 3 && i < 50000) {
          try {
            write(i);
            failures = 0;
          } on SqliteException {
            failures++;
          }
          i++;
        }
        expect(failures, 3, reason: 'no room left $label');
      }

      final big = List.filled(200, 'x').join();
      untilFull((i) => store.setMeta('meta-big-$i', big), 'in meta for a big row');
      untilFull((i) => store.setMeta('m$i', 'x'), 'in meta for the smallest row');
      untilFull((i) => store.queueComment(1, 'filler $i $big', operationId: 'op-filler-$i'),
          'in the queue for a big row');
      untilFull((i) => store.queueComment(1, 'x', operationId: 'op-f$i'),
          'in the queue for a small row');
    }

    test('the words are kept and the receipt says plainly that they were not saved', () async {
      final server = FakeServer();
      final engine = openEngineWithRealIds(server);
      await engine.pull();
      fillDisk(engine.store);

      final receipt = engine.editTask(1, title: 'typed with no room left');
      expect(receipt.notSaved, isTrue);
      expect(receipt.queued, isFalse);
      expect(receipt.code, 'disk_full');
      expect(receipt.message, contains('disk is full'));
      final kept = engine.unsavedWrites().single;
      expect(kept.changes['title'], 'typed with no room left');
      expect(kept.code, 'disk_full');
      expect(kept.entityId, '1');
      expect(kept.message, contains('could not save'));
      expect(engine.store.allOps().any((o) => o.operationId == kept.operationId), isFalse,
          reason: 'nothing was written, so nothing pretends to be waiting for a line');
      expect(engine.visibleTasks().firstWhere((t) => t.taskId == 1).title, 'Script',
          reason: 'nothing was saved, so the row is untouched and the card must say so from the receipt');
    });

    test('freeing space and trying again saves the same words under the same operation id', () async {
      final server = FakeServer();
      final engine = openEngineWithRealIds(server);
      await engine.pull();
      fillDisk(engine.store);

      final receipt = engine.editTask(1, title: 'typed with no room left');
      expect(receipt.notSaved, isTrue);
      final kept = engine.unsavedWrites().single;

      engine.store.debugMaxPageCount(1000000); // the person freed some space
      expect(engine.retryUnsaved(kept.id), isTrue);
      expect(engine.unsavedWrites(), isEmpty);
      expect(engine.store.queuedOps().any((o) => o.operationId == kept.operationId), isTrue,
          reason: 'the same intent keeps the same operation id: it never reached the server');
      expect(engine.visibleTasks().firstWhere((t) => t.taskId == 1).title, 'typed with no room left');

      await engine.push();
      expect(server.rows['task']!['1']!['title'], 'typed with no room left');
    });

    test('a push that cannot record its answer still keeps the write, and never doubles it', () async {
      final server = FakeServer();
      final engine = openEngineWithRealIds(server);
      await engine.pull();
      server.online = false;
      final opId = engine.editTask(1, title: 'typed before the disk filled').operationId;
      expect(opId, isNotNull);
      server.online = true;

      fillDisk(engine.store); // the disk fills while the write is still queued
      await engine.push(); // the server takes it, the answer cannot be written down

      final op = engine.store.allOps().firstWhere((o) => o.operationId == opId);
      expect(op.state, 'pending', reason: 'nothing is marked sent when the answer could not be recorded');

      engine.store.debugMaxPageCount(1000000); // room again
      final push = await engine.push();
      expect(push.outcomes.first.operationId, opId);
      expect(push.outcomes.first.status, 'duplicate', reason: 'the same operation id, so no second write');
      expect(server.applications[opId!], 1);
      expect(engine.visibleTasks().firstWhere((t) => t.taskId == 1).title, 'typed before the disk filled');
      expect(engine.visibleTasks().firstWhere((t) => t.taskId == 1).syncState, 'synced');
    });

    test('a comment typed with no room is kept the same way, and can be dropped', () async {
      final server = FakeServer();
      final engine = openEngineWithRealIds(server);
      await engine.pull();
      fillDisk(engine.store);

      final receipt = engine.addComment(1, 'a note I do not want to lose');
      expect(receipt.notSaved, isTrue);
      final kept = engine.unsavedWrites().single;
      expect(kept.entityType, 'task_comment');
      expect(kept.changes['text'], 'a note I do not want to lose');
      expect(engine.store.allOps().any((o) => o.operationId == kept.operationId), isFalse);

      expect(engine.discardUnsaved(kept.id), isTrue);
      expect(engine.unsavedWrites(), isEmpty);
      expect(engine.discardUnsaved(kept.id), isFalse);
    });

    test('the kept words survive a lock and unlock in the same run of the app', () async {
      final server = FakeServer();
      final engine = openEngineWithRealIds(server);
      await engine.pull();
      fillDisk(engine.store);
      engine.editTask(1, title: 'typed with no room left');
      engine.store.close();

      final reopened = openEngineWithRealIds(server);
      expect(reopened.unsavedWrites().single.changes['title'], 'typed with no room left');
      reopened.store.close();
    });
  });

  group('the file says which shape it is', () {
    test('a new file is stamped with the shape this build writes', () {
      final store = LocalStore.openForAccount(directory: tmp.path, userId: 5);
      expect(store.fileSchemaVersion, LocalStore.schemaVersion);
      expect(store.meta('schema_version'), '${LocalStore.schemaVersion}');
      store.close();
    });

    test('a file from a newer build is refused, plainly, and left exactly as it was', () {
      // A file in the oldest shape, stamped forward the way a newer build would.
      final path = '${tmp.path}/client-6.db';
      final raw = sqlite3.open(path);
      raw.execute('CREATE TABLE meta(key TEXT PRIMARY KEY, value TEXT)');
      raw.execute("INSERT INTO meta(key, value) VALUES('schema_version', '99')");
      raw.execute("INSERT INTO meta(key, value) VALUES('note', 'work from a newer build')");
      raw.execute('CREATE TABLE task(task_id INTEGER PRIMARY KEY, title TEXT)');
      raw.execute("INSERT INTO task(task_id, title) VALUES(1, 'the newer build task')");
      raw.dispose();

      SchemaTooNewException? refusal;
      try {
        LocalStore.open(path: path);
      } on SchemaTooNewException catch (error) {
        refusal = error;
      }
      expect(refusal, isNotNull, reason: 'a file from a newer build must not open');
      expect(refusal!.fileVersion, 99);
      expect(refusal.buildVersion, LocalStore.schemaVersion);

      // What a person is shown: a plain sentence they can act on, not a Dart
      // exception with a prefix.
      expect('$refusal', contains('newer version of the program'));
      expect('$refusal', contains('Nothing here was changed'));
      expect('$refusal', isNot(contains('Exception')));
      expect('$refusal', isNot(contains('Bad state')));

      // Nothing was migrated or rewritten on the way to the refusal.
      final after = sqlite3.open(path);
      expect(after.select("SELECT value FROM meta WHERE key = 'schema_version'").first['value'], '99');
      expect(after.select("SELECT value FROM meta WHERE key = 'note'").first['value'],
          'work from a newer build');
      final columns = after.select('PRAGMA table_info(task)').map((r) => r['name']).toSet();
      expect(columns, {'task_id', 'title'}, reason: 'no migration ran on a file it refused');
      expect(after.select('SELECT title FROM task').first['title'], 'the newer build task');
      after.dispose();
    });

    test('a newer build that RENAMED a column is refused, not read as empty data', () {
      // The silent case: a build renames `title` to `headline` and never moves
      // the stamp. Without the column check this file opens and every task
      // shows an empty title - wrong data, no error, nothing to act on.
      final path = '${tmp.path}/client-12.db';
      final first = LocalStore.openForAccount(directory: tmp.path, userId: 12);
      first.close();

      final raw = sqlite3.open(path);
      raw.execute('ALTER TABLE task RENAME COLUMN title TO headline');
      raw.execute("INSERT INTO task(task_id, headline, status) VALUES(3, 'renamed by a newer build', 'Task')");
      raw.dispose();

      SchemaMismatchException? refusal;
      try {
        LocalStore.open(path: path);
      } on SchemaMismatchException catch (error) {
        refusal = error;
      }
      expect(refusal, isNotNull, reason: 'a renamed column must not be read as an empty one');
      expect(refusal!.table, 'task');
      expect(refusal.missing, ['title']);
      expect('$refusal', contains('different version of the program'));
      expect('$refusal', contains('Install the version you used on this PC'));
      expect('$refusal', contains('Nothing here was changed'));
      expect('$refusal', isNot(contains('Exception')));
      expect(refusal, isA<LocalFileUnreadableException>(),
          reason: 'a screen catches one type for every unreadable file');

      // The file is exactly as the newer build left it: no migration ran, the
      // renamed data is still there, the stamp was not rewritten.
      final after = sqlite3.open(path);
      expect(after.select("SELECT value FROM meta WHERE key = 'schema_version'").first['value'],
          '${LocalStore.schemaVersion}');
      final columns = after.select('PRAGMA table_info(task)').map((r) => r['name']).toSet();
      expect(columns, contains('headline'));
      expect(columns, isNot(contains('title')), reason: 'the refusal added nothing back');
      expect(after.select('SELECT headline FROM task WHERE task_id = 3').first['headline'],
          'renamed by a newer build');
      after.dispose();
    });

    test('a newer build that renamed a column AND stamped forward is refused by the stamp first', () {
      final path = '${tmp.path}/client-13.db';
      final first = LocalStore.openForAccount(directory: tmp.path, userId: 13);
      first.close();

      final raw = sqlite3.open(path);
      raw.execute('ALTER TABLE task RENAME COLUMN title TO headline');
      raw.execute("UPDATE meta SET value = '2' WHERE key = 'schema_version'");
      raw.dispose();

      expect(
        () => LocalStore.open(path: path),
        throwsA(isA<SchemaTooNewException>()),
        reason: 'the stamp is checked before the columns',
      );
    });

    test('a newer build that dropped a column this build reads is refused the same way', () {
      final path = '${tmp.path}/client-14.db';
      final first = LocalStore.openForAccount(directory: tmp.path, userId: 14);
      first.close();

      final raw = sqlite3.open(path);
      raw.execute('ALTER TABLE outbox DROP COLUMN last_error');
      raw.dispose();

      expect(
        () => LocalStore.open(path: path),
        throwsA(isA<SchemaMismatchException>().having((e) => e.table, 'table', 'outbox')),
      );
    });

    test('a file stamped with this exact shape opens', () {
      final first = LocalStore.openForAccount(directory: tmp.path, userId: 7);
      first.setMeta('note', 'still here');
      first.close();
      final second = LocalStore.openForAccount(directory: tmp.path, userId: 7);
      expect(second.meta('note'), 'still here');
      expect(second.fileSchemaVersion, LocalStore.schemaVersion);
      second.close();
    });

    test('a file from a build that only added a column opens, because the stamp did not move', () {
      final first = LocalStore.openForAccount(directory: tmp.path, userId: 11);
      first.close();

      // A later build adds a column and leaves the stamp where it is, because
      // this build can still read the file: that is the additive rule.
      final raw = sqlite3.open('${tmp.path}/client-11.db');
      raw.execute('ALTER TABLE task ADD COLUMN a_field_from_a_later_build TEXT');
      raw.execute("INSERT INTO task(task_id, title, a_field_from_a_later_build) VALUES(4, 'theirs', 'x')");
      raw.dispose();

      final reopened = LocalStore.openForAccount(directory: tmp.path, userId: 11);
      expect(reopened.fileSchemaVersion, LocalStore.schemaVersion);
      expect(reopened.task(4)!.title, 'theirs', reason: 'a column this build does not know changes nothing');
      reopened.close();
    });

    test('the stamp is read before anything is written, so a newer file is never half-migrated', () {
      // The refused file above is the proof; this is the same claim from the
      // other side: an older file is migrated only once it is known to be old
      // enough, and ends up stamped.
      final path = '${tmp.path}/client-8.db';
      final raw = sqlite3.open(path);
      raw.execute('CREATE TABLE meta(key TEXT PRIMARY KEY, value TEXT)');
      raw.execute('CREATE TABLE outbox(op_id TEXT PRIMARY KEY, entity_type TEXT, entity_id TEXT, '
          "action TEXT, payload TEXT, base_version INTEGER, state TEXT NOT NULL DEFAULT 'pending', "
          'attempts INTEGER NOT NULL DEFAULT 0, last_error TEXT, server_response TEXT, created_at TEXT)');
      raw.dispose();

      final store = LocalStore.open(path: path);
      expect(store.fileSchemaVersion, LocalStore.schemaVersion);
      expect(store.count('outbox'), 0);
      store.close();
    });
  });

  group('the pull itself', () {
    test('a cursor that does not move forward does not hang the pull', () async {
      final server = FakeServer()..stuckCursor = true;
      final engine = openEngine(server);
      await engine.pull().timeout(const Duration(seconds: 5));
      expect(server.changesCalls, lessThan(20));
      expect(engine.visibleTasks(), hasLength(2));
    });

    test('a paged pull reads every page and keeps a cursor', () async {
      final server = FakeServer()..pageSize = 1;
      final engine = openEngine(server);
      await engine.pull();
      expect(engine.visibleTasks(), hasLength(2));
      expect(engine.store.meta('cursor:task'), isNotNull);
      await engine.pull();
      expect(engine.visibleTasks(), hasLength(2));
    });

    test('a sweep that fails midway blanks nothing', () async {
      final server = FakeServer();
      final engine = openEngine(server);
      await engine.pull();
      await engine.sweep();
      expect(engine.visibleTasks(), hasLength(2));

      server.online = false;
      await expectLater(engine.sweep(), throwsA(anything));
      expect(engine.visibleTasks(), hasLength(2),
          reason: 'a broken line is not the same thing as losing access');
    });
  });
}
