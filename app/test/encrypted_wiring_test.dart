/// The app half of encryption, end to end: a real SecureStore, a real PIN, a
/// real database key and a real encrypted file, driven through AppState.
///
/// The other wiring tests open the store with `key: null` because the test
/// process has plain SQLite. That is why a green suite could hide a broken PIN
/// path. This file refuses to run without a SQLCipher library instead of
/// quietly proving the wrong thing.
library;

import 'dart:ffi';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gempire_desktop/src/app_state.dart';
import 'package:gempire_desktop/src/secure_store.dart';
import 'package:gempire_sync/gempire_sync.dart';
import 'package:sqlite3/open.dart';

class MemoryKeyStore implements KeyValueStore {
  final Map<String, String> data = {};
  @override
  Future<String?> read(String key) async => data[key];
  @override
  Future<void> write(String key, String value) async => data[key] = value;
  @override
  Future<void> delete(String key) async => data.remove(key);
}

class OfflineTransport implements SyncTransport {
  @override
  Future<bool> ping() async => false;
  @override
  Future<Capabilities> capabilities() async => throw StateError('offline');
  @override
  Future<ChangePage> changes({required String entityType, String? cursor, int limit = 100}) async =>
      throw StateError('offline');
  @override
  Future<List<MutationOutcome>> mutate(List<OutboxOp> ops) async => throw StateError('offline');
  @override
  Future<Map<String, dynamic>> post(String path, Map<String, dynamic> body) async =>
      throw StateError('offline');
}

void main() {
  final cipher = Platform.environment['GEMPIRE_SQLCIPHER'];
  final unavailable = (cipher == null || cipher.isEmpty)
      ? 'set GEMPIRE_SQLCIPHER to a SQLCipher library to run the app encryption tests'
      : null;

  setUpAll(() {
    if (unavailable != null) {
      // Say it out loud: a silent skip is how the app suite stayed green while
      // the PIN path was broken.
      // ignore: avoid_print
      print('SKIPPED: $unavailable');
      return;
    }
    open.overrideFor(OperatingSystem.linux, () => DynamicLibrary.open(cipher!));
  });

  late Directory tmp;
  late MemoryKeyStore kv;
  late SecureStore secure;

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('gempire-encrypted');
    kv = MemoryKeyStore();
    secure = SecureStore(keyStore: kv);
  });
  tearDown(() => tmp.deleteSync(recursive: true));

  String filePath(int userId) => '${tmp.path}/client-$userId.db';

  AppState buildApp() {
    final app = AppState(
      secure: secure,
      storeOpener: (userId, key) async =>
          LocalStore.openForAccount(directory: tmp.path, userId: userId, key: key),
      accountPathFor: (userId) async => filePath(userId),
      transportFactory: (baseUrl, token) => OfflineTransport(),
    );
    addTearDown(app.dispose);
    return app;
  }

  bool looksPlaintext(String path) {
    final file = File(path);
    if (!file.existsSync() || file.lengthSync() < 16) return true;
    return String.fromCharCodes(file.openSync().readSync(16)).startsWith('SQLite format 3');
  }

  testWidgets('a real PIN opens a real encrypted file, and the queue survives lock and sign-out',
      (tester) async {
    final app = buildApp();
    await app.load();
    app.account = {'user_id': 7, 'name': 'Local Test Worker', 'email': 'w@example.local'};
    secure.bindAccount(7);
    await app.choosePin('123456');
    expect(app.ready, isTrue);
    expect(looksPlaintext(filePath(7)), isFalse, reason: 'the file on disk must be encrypted');

    await app.addComment(1, 'written with no line');
    expect(app.queued, 1);

    // Locked: a wrong PIN does not open it, and does not lose anything.
    app.lockNow();
    expect(app.ready, isFalse);
    expect(await app.unlock('654321'), isFalse);
    expect(app.locked, isTrue);

    // The right PIN opens the same file and finds the queue.
    expect(await app.unlock('123456'), isTrue);
    expect(app.queued, 1);

    // Once more, to prove a lock is repeatable.
    app.lockNow();
    expect(await app.unlock('123456'), isTrue);
    expect(app.queued, 1);

    // Signing out wipes the mirror and keeps the queue, still encrypted.
    await app.signOut();
    expect(looksPlaintext(filePath(7)), isFalse);
    final key = await secure.unlock('123456');
    expect(key, isNotNull, reason: 'the PIN record has to outlive sign-out for the queue to be openable');
    final reopened = LocalStore.openForAccount(directory: tmp.path, userId: 7, key: key);
    expect(reopened.queuedOps().single.payload['body']['text'], 'written with no line');
    reopened.close();
  }, skip: unavailable != null);

  testWidgets('a four-character PIN sets, survives a restart, and opens the file', (tester) async {
    // His rule, and the whole point of the test: the floor is four and what he
    // types is his choice. This walks the exact path he will: choose a PIN,
    // close the app, open it again, type the PIN, and the database opens.
    final app = buildApp();
    await app.load();
    app.account = {'user_id': 7, 'name': 'Local Test Worker', 'email': 'w@example.local'};
    secure.bindAccount(7);

    expect(await app.choosePin('1234'), isTrue);
    expect(app.ready, isTrue);
    await app.addComment(1, 'typed with a four-character PIN');
    expect(app.queued, 1);
    expect(looksPlaintext(filePath(7)), isFalse, reason: 'a four-character PIN still encrypts');

    // Closing the app: the same thing the lock and the exit do.
    app.lockNow();
    expect(app.ready, isFalse);
    expect(app.locked, isTrue);

    // Opening it again with the same four characters.
    expect(await app.unlock('1234'), isTrue);
    expect(app.ready, isTrue);
    expect(app.queued, 1, reason: 'the queue is still there behind the PIN');

    // And a wrong one is still wrong.
    app.lockNow();
    expect(await app.unlock('1235'), isFalse);
    expect(app.ready, isFalse);
  }, skip: unavailable != null);

  testWidgets('an earlier build record blocks the open, and start fresh ends with the person working',
      (tester) async {
    // What an old PC looks like: the old keys, and a file encrypted with a key
    // this build cannot derive.
    kv.data['pin_salt'] = 'c2FsdA==';
    kv.data['db_salt'] = 'c2FsdA==';
    kv.data['pin_check'] = 'abc';
    final old = LocalStore.open(path: filePath(7), key: 'a' * 64);
    old.close();

    final app = buildApp();
    await app.load();
    app.account = {'user_id': 7, 'name': 'Local Test Worker', 'email': 'w@example.local'};
    secure.bindAccount(7);

    // The gate must not offer a fresh PIN, and choosing one must not mint a key
    // over the old file.
    expect(await secure.hasPin, isTrue);
    expect(await app.choosePin('123456'), isFalse);
    // The wiring puts it on the blocking panel, not in a snackbar: the person
    // is at a gate that will not open, so the sentence has to stay on screen.
    expect(app.fileBlocked, isA<LegacyPinRecordException>());
    expect(app.error, isNull);
    expect(app.ready, isFalse);
    expect(kv.data.containsKey('pin:u7'), isFalse);

    // "Start fresh on this PC", pressed rather than imitated: it has to find
    // and delete the file by itself, with no store open to ask, or the person
    // lands back on this same panel for ever.
    await app.startFreshOnThisPc();
    expect(File(filePath(7)).existsSync(), isFalse, reason: 'the old file is gone');
    expect(await secure.hasLegacyPin, isFalse, reason: 'and so is the record that pointed at it');
    expect(await app.choosePin('123456'), isTrue);
    expect(app.ready, isTrue);
    await app.addComment(1, 'after starting fresh');
    expect(app.queued, 1);
    expect(looksPlaintext(filePath(7)), isFalse, reason: 'the new file is encrypted too');
  }, skip: unavailable != null);
}
