/// SQLCipher is a requirement for the Windows desktop build (shared office
/// PCs), so the engine's guard has to be real in both directions: refuse to
/// open an unencrypted file that was asked to be encrypted, and actually
/// encrypt when a SQLCipher library is present.
///
/// Runs in its own file because the sqlite3 package binds one native library
/// per process.
library;

import 'dart:io';

import 'package:gempire_sync/gempire_sync.dart';
import 'package:test/test.dart';

import 'support/sqlite_libs.dart';

void main() {
  final cipher = sqlCipherLibrary;

  // Point the process at one library either way. Without this, a machine that
  // has no `libsqlite3.so` under that exact name fails to open the file at all
  // and the "refused when there is no SQLCipher" case passes for the wrong
  // reason: the guard was never reached.
  setUpAll(() => useSqliteLibrary(cipher ?? plainSqliteLibrary));

  test('the file is encrypted at rest and needs the right key', () {
    if (cipher == null) {
      markTestSkipped('set GEMPIRE_SQLCIPHER to a SQLCipher library to run this');
      return;
    }
    final dir = Directory.systemTemp.createTempSync('gempire-cipher');
    addTearDown(() => dir.deleteSync(recursive: true));
    final path = '${dir.path}/client-9.db';

    final store = LocalStore.open(path: path, key: 'correct horse battery staple');
    store.setMeta('note', 'company data that must not be readable on disk');
    store.close();

    final raw = File(path).readAsBytesSync();
    expect(String.fromCharCodes(raw.take(16)), isNot('SQLite format 3\u0000'),
        reason: 'an encrypted file must not carry the plain SQLite header');

    expect(() => LocalStore.open(path: path, key: 'wrong key').count('meta'), throwsA(anything));

    final reopened = LocalStore.open(path: path, key: 'correct horse battery staple');
    expect(reopened.meta('note'), 'company data that must not be readable on disk');
    reopened.close();
  });

  test('without a SQLCipher library, asking for encryption fails loudly', () {
    if (cipher != null) return; // covered by engine_test on the plain library
    expect(() => LocalStore.open(path: '${Directory.systemTemp.path}/nope.db', key: 'k'),
        throwsA(isA<StateError>()));
  });
}
