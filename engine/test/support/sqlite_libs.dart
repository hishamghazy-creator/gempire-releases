/// Points the sqlite3 package at a specific native library.
///
/// The Flutter app gets its SQLite (and SQLCipher) from the platform plugin
/// (`sqlite3_flutter_libs` / `sqlcipher_flutter_libs`). On a bare Dart VM --
/// which is how the engine's tests run -- nothing provides those symbols, so
/// the tests name the library explicitly.
library;

import 'dart:ffi';
import 'dart:io';

import 'package:sqlite3/open.dart';

void useSqliteLibrary(String path) {
  open.overrideFor(OperatingSystem.linux, () => DynamicLibrary.open(path));
}

String get plainSqliteLibrary => Platform.environment['GEMPIRE_SQLITE'] ?? 'libsqlite3.so.0';

String? get sqlCipherLibrary {
  final path = Platform.environment['GEMPIRE_SQLCIPHER'];
  return (path == null || path.isEmpty) ? null : path;
}
