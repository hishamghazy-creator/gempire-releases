/// Where the database lives, and the one-time move out of the old place.
///
/// The rule these tests hold: the database is never inside the program folder,
/// never in Roaming on Windows, and an existing database is copied - never
/// moved, never overwritten, never deleted - so a PC that has been signed in for
/// weeks keeps its PIN and its unsent queue across the change.
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gempire_desktop/src/data_location.dart';

void main() {
  late Directory root;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('erp-data-');
  });

  tearDown(() async {
    if (await root.exists()) await root.delete(recursive: true);
  });

  Future<Directory> dir(String name) async {
    final d = Directory('${root.path}${Platform.pathSeparator}$name');
    await d.create(recursive: true);
    return d;
  }

  Future<void> writeDb(Directory where, int userId, {String body = 'cipher'}) async {
    await File('${where.path}${Platform.pathSeparator}client-$userId.db').writeAsString(body);
  }

  group('the location', () {
    test('a Windows PC gets %LOCALAPPDATA%\\G-Empire\\ERP\\data', () async {
      if (!Platform.isWindows) {
        // The Windows branch is decided by the platform the app runs on; on a
        // Linux test machine the same call has to fall back to the support
        // directory rather than inventing a Windows path.
        final dir = await erpDataDirectory(supportDirectory: () async => Directory.systemTemp);
        expect(dir.path, '${Directory.systemTemp.path}${Platform.pathSeparator}data');
        return;
      }
      final dir = await erpDataDirectory(localAppData: root.path);
      expect(dir.path, endsWith('G-Empire${Platform.pathSeparator}ERP${Platform.pathSeparator}data'));
    });

    test('the state root and the data folder are one tree', () async {
      final root = await erpStateDirectory(supportDirectory: () async => Directory.systemTemp);
      final data = await erpDataDirectory(supportDirectory: () async => Directory.systemTemp);
      expect(data.path, '${root.path}${Platform.pathSeparator}data');
    });

    test('the folder is created by the move if it is missing', () async {
      final legacy = await dir('roaming');
      await writeDb(legacy, 3);
      final target = Directory('${root.path}${Platform.pathSeparator}a'
          '${Platform.pathSeparator}b');
      expect(await target.exists(), isFalse);

      final result = await migrateLegacyDatabase(legacy: legacy, target: target);

      expect(result.copied, 1);
      expect(await target.exists(), isTrue);
      expect(File('${target.path}${Platform.pathSeparator}client-3.db').existsSync(), isTrue);
    });
  });

  group('the move', () {
    test('copies the account database and leaves the old one in place', () async {
      final legacy = await dir('roaming');
      final target = await dir('local');
      await writeDb(legacy, 7);

      final result = await migrateLegacyDatabase(legacy: legacy, target: target);

      expect(result.copied, 1);
      expect(result.moved, isTrue);
      expect(result.keptAt, legacy.path);
      expect(File('${target.path}${Platform.pathSeparator}client-7.db').readAsStringSync(), 'cipher');
      expect(File('${legacy.path}${Platform.pathSeparator}client-7.db').existsSync(), isTrue,
          reason: 'the old copy is the fallback if the new one cannot be opened');
    });

    test('takes the -wal and -shm files with it', () async {
      final legacy = await dir('roaming');
      final target = await dir('local');
      await writeDb(legacy, 1);
      await File('${legacy.path}${Platform.pathSeparator}client-1.db-wal').writeAsString('w');
      await File('${legacy.path}${Platform.pathSeparator}client-1.db-shm').writeAsString('s');

      final result = await migrateLegacyDatabase(legacy: legacy, target: target);

      expect(result.copied, 3);
      expect(File('${target.path}${Platform.pathSeparator}client-1.db-wal').existsSync(), isTrue);
    });

    test('never overwrites a database that is already in the new place', () async {
      final legacy = await dir('roaming');
      final target = await dir('local');
      await writeDb(legacy, 5, body: 'old');
      await writeDb(target, 5, body: 'newer work');

      final result = await migrateLegacyDatabase(legacy: legacy, target: target);

      expect(result.copied, 0);
      expect(File('${target.path}${Platform.pathSeparator}client-5.db').readAsStringSync(), 'newer work');
    });

    test('nothing to move when the old place was never used', () async {
      final legacy = await dir('roaming');
      final target = await dir('local');

      final result = await migrateLegacyDatabase(legacy: legacy, target: target);

      expect(result.copied, 0);
      expect(result.moved, isFalse);
      expect(result.keptAt, isNull);
    });

    test('same folder twice does nothing', () async {
      final only = await dir('only');
      await writeDb(only, 2);

      final result = await migrateLegacyDatabase(legacy: only, target: only);

      expect(result.copied, 0);
    });

    test('a folder that does not exist is not an error', () async {
      final target = await dir('local');
      final missing = Directory('${root.path}${Platform.pathSeparator}never-there');

      final result = await migrateLegacyDatabase(legacy: missing, target: target);

      expect(result.copied, 0);
    });
  });
}

Directory dir_() => Directory.systemTemp;
