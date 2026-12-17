/// Where the ERP keeps the local database, and how an existing copy gets there.
///
/// The rule: the database never lives inside the program's own folder, and on
/// Windows it never lives in Roaming either. Roaming AppData is copied at logon
/// on a domain PC, and a SQLCipher file that syncs at every logon is a slow
/// logon and, eventually, a database that two machines write at once.
///
/// So on Windows the database lives in `%LOCALAPPDATA%\G-Empire\ERP\data`. The
/// key that opens it is NOT moved: the secure-storage plugin keeps it in its own
/// store, and a database whose key was left behind cannot be opened at all. Only
/// the database files move, and the move is a copy.
///
/// Everything here takes its paths as arguments so it can be tested without a
/// Windows machine, which is where the tests run.
library;

import 'dart:io';

import 'package:path_provider/path_provider.dart';


const String kDataFolderName = 'G-Empire';
const String kAppFolderName = 'ERP';
const String kDataLeaf = 'data';

/// `%LOCALAPPDATA%\G-Empire\ERP` on Windows; the app support directory
/// everywhere else (a development machine, or a test).
///
/// This is the one place the ERP's per-user root is defined. The database lives
/// in `data` under it, and everything that is neither the program nor the
/// database lives beside that: the heartbeat the updater waits for, the list of
/// versions rolled back on this PC, the downloaded setup, the logs.
///
/// The rule that matters: **nobody derives this from the executable's path.**
/// An installed program is at `%LOCALAPPDATA%\Programs\G-Empire ERP`, whose
/// parent is `...\Programs` - so a script that takes "the folder above the exe"
/// writes its heartbeat somewhere the app never looks, and a good build gets
/// rolled back for it. The app and `updater.ps1` both come here instead, and
/// `updater.ps1` hard-codes the same path because PowerShell cannot call Dart.
Future<Directory> erpStateDirectory({
  String? localAppData,
  Future<Directory> Function()? supportDirectory,
}) async {
  final support = supportDirectory ?? getApplicationSupportDirectory;
  final local = localAppData ?? Platform.environment['LOCALAPPDATA'];
  if (!Platform.isWindows || local == null || local.trim().isEmpty) {
    final dir = await support();
    await dir.create(recursive: true);
    return dir;
  }
  final dir = Directory('$local${Platform.pathSeparator}$kDataFolderName'
      '${Platform.pathSeparator}$kAppFolderName');
  await dir.create(recursive: true);
  return dir;
}

/// The database folder: `erpStateDirectory()/data`.
Future<Directory> erpDataDirectory({
  String? localAppData,
  Future<Directory> Function()? supportDirectory,
}) async {
  final root = await erpStateDirectory(
    localAppData: localAppData,
    supportDirectory: supportDirectory,
  );
  final dir = Directory('${root.path}${Platform.pathSeparator}$kDataLeaf');
  await dir.create(recursive: true);
  return dir;
}

/// What a migration did, so the app can say something true about it.
class DataMigration {
  const DataMigration({required this.copied, required this.keptAt});

  /// Database files copied into the new folder. Zero means there was nothing to
  /// move: either this PC was already on the new location, or it had never been
  /// signed in on the old one.
  final int copied;

  /// Where the old copy still is. Never deleted: if the copy turns out to be
  /// unusable, the previous database is still on the PC and still openable.
  final String? keptAt;

  bool get moved => copied > 0;
}

/// What the last migration in this process did, so the app can say it in the
/// log once the database is actually open. A move nobody can see is a move
/// nobody can check.
class DataLocationReport {
  static DataMigration? last;

  /// One line, appended to `migration.log` beside the database. It carries the
  /// counts from *after* the database was opened, which is the only version of
  /// the number that means anything: files copied is not the same as tasks the
  /// person can see.
  static Future<void> writeLine(Directory dataDir, String line) async {
    try {
      final log = File('${dataDir.parent.path}${Platform.pathSeparator}migration.log');
      await log.writeAsString(
        '${DateTime.now().toUtc().toIso8601String()} $line\n',
        mode: FileMode.append,
        flush: true,
      );
    } on FileSystemException {
      // A log that cannot be written must never stop the app from opening.
    }
  }
}

/// Copies an existing database from the old location into the new one, once.
///
/// Only `client-*.db` files (and their `-wal` / `-shm` companions) move: those
/// are the account databases. Nothing is deleted, and if the new folder already
/// holds a database this does nothing at all - a second migration must never
/// overwrite work that is already there.
Future<DataMigration> migrateLegacyDatabase({
  required Directory legacy,
  required Directory target,
}) async {
  if (legacy.absolute.path == target.absolute.path) {
    return const DataMigration(copied: 0, keptAt: null);
  }
  final List<File> old;
  try {
    old = legacy.listSync().whereType<File>().where((f) {
      final name = f.uri.pathSegments.last;
      return name.startsWith('client-') && name.contains('.db');
    }).toList();
  } on FileSystemException {
    return const DataMigration(copied: 0, keptAt: null);
  }
  if (old.isEmpty) return const DataMigration(copied: 0, keptAt: null);

  // A target that does not exist yet holds nothing, so there is nothing that
  // could be overwritten - and listing it would throw.
  if (target.existsSync()) {
    final already = target.listSync().whereType<File>().any((f) {
      final name = f.uri.pathSegments.last;
      return name.startsWith('client-') && name.endsWith('.db');
    });
    if (already) return DataMigration(copied: 0, keptAt: legacy.path);
  }

  await target.create(recursive: true);
  var copied = 0;
  for (final file in old) {
    final name = file.uri.pathSegments.last;
    try {
      await file.copy('${target.path}${Platform.pathSeparator}$name');
      copied++;
    } on FileSystemException {
      // A file that cannot be copied is not a reason to lose the app: the old
      // database is untouched, and the person signs in and syncs. Counting what
      // did arrive keeps the report honest.
      continue;
    }
  }
  final result = DataMigration(copied: copied, keptAt: legacy.path);
  DataLocationReport.last = result;
  return result;
}
