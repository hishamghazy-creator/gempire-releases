/// The local database: a mirror of what this person may see, plus the outbox
/// of what they have written and the server has not accepted yet.
///
/// The rules that live here are the reason this class is not just a table
/// wrapper:
///
///  * The server's copy of a record is stored separately from what the person
///    is shown. What the person sees is the server's copy with their own
///    unaccepted words laid over it, field by field. Pulling the server's copy
///    therefore never loses an edit and never shows a refused edit as sent.
///  * An operation stays part of that overlay until the server's own copy is
///    seen to contain it. "Applied" from the server is not the same thing as
///    "the row now shows it": a lost answer, or a `duplicate` with no row in
///    it, keeps the person's text on screen until a pull confirms it.
///  * A record the server stops returning for this person is removed from the
///    readable mirror and every piece of its content is blanked in the file
///    itself, so it cannot be read by opening the database. Only the person's
///    own unsent text about it survives, in the outbox.
library;

import 'dart:convert';
import 'dart:io';

import 'package:sqlite3/sqlite3.dart';

import 'models.dart';
import 'posts.dart';

class TaskRow {
  TaskRow({
    required this.taskId,
    required this.title,
    required this.description,
    required this.status,
    required this.dueDate,
    required this.stageId,
    required this.syncState,
    required this.syncNote,
    required this.hidden,
  });

  final int taskId;
  final String? title;
  final String? description;
  final String? status;
  final String? dueDate;
  final int? stageId;
  final String syncState;
  final String? syncNote;
  final bool hidden;
}

/// A board column: one stage of a workflow, as the server returned it.
class StageRow {
  StageRow({
    required this.stageId,
    required this.workflowId,
    required this.number,
    required this.name,
    required this.status,
  });

  final int stageId;
  final int workflowId;
  final int number;
  final String name;
  final String? status;
}

class RefusedRow {
  RefusedRow({
    required this.entityId,
    required this.ownChanges,
    required this.serverSays,
    required this.state,
    this.serverCode,
    this.serverValues = const {},
  });
  final int entityId;
  final Map<String, dynamic> ownChanges;

  /// The server's English sentence, kept as the fallback for a code the
  /// screen does not know.
  final String serverSays;

  /// Stable code and its values, so the screen can phrase the refusal itself.
  final String? serverCode;
  final Map<String, dynamic> serverValues;
  final String state;
}

/// One notification, as the sync feed delivers it. The trigger type is the
/// server's stable word; the screen turns it into the person's language.
class NotificationRow {
  NotificationRow({
    required this.notificationId,
    required this.triggerType,
    this.relatedTaskId,
    this.relatedEscalationId,
    required this.createdAt,
    this.readAt,
  });

  final int notificationId;
  final String triggerType;
  final int? relatedTaskId;
  final int? relatedEscalationId;
  final String createdAt;
  final String? readAt;

  bool get unread => readAt == null || readAt!.isEmpty;
}

/// A local file this build cannot read.
///
/// It is thrown instead of opening the file, and the file is left exactly as
/// it was: no migration, no write, no delete. That is what makes a rollback to
/// an older build a clean refusal here rather than a second failure after the
/// updater has already decided to go back.
///
/// [message] is a plain sentence a person can act on, and [toString] is that
/// same sentence, so a screen that shows the error shows it and not a Dart
/// exception with a prefix.
abstract class LocalFileUnreadableException implements Exception {
  const LocalFileUnreadableException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// The file was written by a newer build than this one, which said so in its
/// stamp.
class SchemaTooNewException extends LocalFileUnreadableException {
  SchemaTooNewException({required this.fileVersion, required this.buildVersion})
      : super('This PC was used by a newer version of the program, and it changed the local data in '
            'a way this version cannot read. Install the newer version again to open your work. '
            'Nothing here was changed.');

  /// The shape the file asks for.
  final int fileVersion;

  /// The newest shape this build understands.
  final int buildVersion;
}

/// The file's tables do not have the columns this build reads: a build renamed
/// or dropped one. This is the failure a stamp alone cannot catch, because the
/// build that did it may never have moved the stamp, and it is the one that
/// would otherwise reach a person as wrong data (an empty title) instead of an
/// error.
class SchemaMismatchException extends LocalFileUnreadableException {
  SchemaMismatchException({required this.table, required this.missing})
      : super('This PC\'s local data was changed by a different version of the program, and this '
            'version cannot read it. Install the version you used on this PC to open your work. '
            'Nothing here was changed.');

  final String table;
  final List<String> missing;
}

/// The local file belongs to a different account on this PC.
///
/// Reachable in ordinary life: a file copied from another machine, a restore
/// from a backup, or a reinstall that renumbered user ids. It is a local file
/// this build cannot open, so it is a [LocalFileUnreadableException] and not a
/// bare StateError - a StateError reaches the generic error path and the person
/// gets an English sentence in a snackbar instead of the panel that tells them
/// what to do about it.
class WrongAccountFileException extends LocalFileUnreadableException {
  WrongAccountFileException({required this.fileAccount, required this.signedInAccount})
      : super('The local data on this PC belongs to a different account. Sign in with the account '
            'that used this PC, or start fresh on this PC. Nothing here was changed.');

  /// The account the file says it belongs to.
  final String fileAccount;

  /// The account that is signed in now.
  final int signedInAccount;
}

/// Thrown when the file cannot be opened with the key that was supplied.
///
/// Kept apart from [StateError] so a caller can tell "this build has no
/// SQLCipher" (a packaging fault) from "this key does not open this file"
/// (a wrong PIN, or another account's file).
class StoreKeyException implements Exception {
  StoreKeyException(this.message);
  final String message;
  @override
  String toString() => message;
}

class LocalStore {
  LocalStore._(this._db, this.path);

  final Database _db;
  final String path;

  /// Entity types this store keeps as a mirror row of their own. A write
  /// answer for anything else is recorded in the outbox and nowhere else.
  ///
  /// `workflow` is a post (the board's card) and `stage` is one of its stage
  /// rows: both are carried by the sync feed, so a queued board write can be
  /// laid over the row the person is looking at instead of waiting for a
  /// line to redraw the card.
  static const mirrored = {'task', 'notification', 'workflow', 'stage'};

  /// The entity types a page draws that the sync protocol can carry today, and
  /// that therefore get a table of their own so the page can read them with no
  /// line: the staff directory (`employee`), the client book (`client`) and the
  /// client service lines (`service`).
  ///
  /// Everything else a page draws - departments, organisational roles, the
  /// finance records, the KPI and performance figures, reports, SLA, the
  /// communication rooms and mail, the attendance register - is not in the
  /// server's `pull_entity_types`, so there is nothing for this file to keep
  /// until the server carries it. Adding a type here without that server change
  /// would only promise a page rows that never arrive.
  static const projected = {'employee', 'client', 'service'};

  /// The newest shape of the local file this build can read.
  ///
  /// It is stamped into `meta` on open, and a file stamped **higher** than
  /// this is refused rather than opened: a newer build may have changed the
  /// shape in a way this one would misread, and the updater can roll a build
  /// back, so an older build can be handed exactly that file.
  ///
  /// The number goes up **only for a change an older build could not read**.
  /// A purely additive change (a new column with a default, which
  /// [_ensureColumn] adds on open) does not move it: an older build ignores a
  /// column it does not know and its own writes leave the default in place,
  /// so a rollback to that older build stays safe without any refusal.
  ///
  /// 0 is a file written before the stamp existed; it is read as the oldest
  /// shape and migrated forward.
  static const int schemaVersion = 1;

  static const String _sqliteHeader = 'SQLite format 3';

  /// The shape the file on disk asks for, as stamped in its `meta`.
  int get fileSchemaVersion => _readSchemaVersion();

  /// One file per account. A second person signing in on the same PC opens
  /// their own file and can never read the first person's rows.
  static String accountPath(String directory, int userId) => '$directory/client-$userId.db';

  /// Opens (and creates) the local database.
  ///
  /// [key] is the passphrase for SQLCipher. When a key is given but the
  /// SQLite library in this build is not SQLCipher, opening FAILS: a database
  /// that only looks encrypted is worse than one that is honestly not.
  static LocalStore open({required String path, String? key}) {
    final wantsEncryption = key != null && key.isNotEmpty;
    if (wantsEncryption) {
      // Before a file is created: a build with no SQLCipher must not leave a
      // plaintext database behind on the way to failing.
      requireSqlCipher();
      if (_isPlaintextFile(path)) {
        throw StoreKeyException(
            'The local database at $path is a plaintext SQLite file, so a key cannot open it. '
            'Run LocalStore.encryptExistingPlaintext(path: ..., key: ...) once to convert it.');
      }
    } else if (_looksEncrypted(path)) {
      throw StoreKeyException(
          'The local database at $path is encrypted, so it cannot be opened without a key.');
    }
    final db = sqlite3.open(path);
    try {
      if (wantsEncryption) {
        final escaped = key.replaceAll("'", "''");
        db.execute("PRAGMA key = '$escaped'");
        // PRAGMA key accepts anything, so the only proof that the key is right
        // is a read that succeeds.
        _verifyKey(db, path);
        // Zero key material and decrypted pages when SQLCipher releases them.
        db.execute('PRAGMA cipher_memory_security = ON');
      }
      // Deleted rows are zeroed in the page, not just unlinked from the b-tree.
      // Without this a mirror wiped at sign-out is still readable in the file by
      // whoever opens it next with the same key.
      db.execute('PRAGMA secure_delete = ON');
      final store = LocalStore._(db, path);
      // Read the stamp before anything is written: a file from a newer build
      // must be refused with the file untouched, not migrated first and then
      // found to be unreadable.
      final found = store._readSchemaVersion();
      if (found > schemaVersion) {
        throw SchemaTooNewException(fileVersion: found, buildVersion: schemaVersion);
      }
      // The stamp is only as good as the build that wrote it. A build that
      // renamed or dropped a column we read may never have moved it, so the
      // columns themselves are checked too: a missing one is a file this build
      // would read wrongly rather than fail on.
      store._checkShape();
      store._migrate();
      if (found != schemaVersion) store._writeSchemaVersion();
      // A file written before those tables existed already holds the pulled
      // rows, in `entity`. Give it the projections once, so an install that
      // synced yesterday draws its pages with no line today.
      store._backfillProjections();
      return store;
    } catch (_) {
      db.dispose();
      rethrow;
    }
  }

  /// Proves the library in this build can encrypt, before any file is created.
  /// Public so the app can check it at startup, where a message can still be
  /// shown, instead of after a sign-in.
  static void requireSqlCipher() {
    final probe = sqlite3.openInMemory();
    String? version;
    try {
      final rows = probe.select('PRAGMA cipher_version');
      version = rows.isEmpty ? null : rows.first.values.first as String?;
    } finally {
      probe.dispose();
    }
    if (version == null || version.isEmpty) {
      throw StateError(
          'SQLCipher is not available in this build, so this database cannot be encrypted. '
          'Refusing to open it as if it were.');
    }
  }

  static void _verifyKey(Database db, String path) {
    try {
      db.select('SELECT count(*) FROM sqlite_master');
    } on SqliteException catch (e) {
      throw StoreKeyException(
          'The local database at $path did not open with this account\'s key. '
          'Either the PIN belongs to a different account on this PC, or the file is damaged. '
          '(${e.message})');
    }
  }

  /// A file with content that does not start with the SQLite magic is
  /// something other than a plain database: encrypted, or not a database.
  static bool _looksEncrypted(String path) {
    final file = File(path);
    return file.existsSync() && file.lengthSync() >= 16 && !_isPlaintextFile(path);
  }

  /// A file that starts with the SQLite magic is not encrypted, whatever key
  /// is supplied.
  static bool _isPlaintextFile(String path) {
    final file = File(path);
    if (!file.existsSync() || file.lengthSync() < 16) return false;
    final raf = file.openSync();
    try {
      final head = raf.readSync(16);
      return head.length == 16 && String.fromCharCodes(head).startsWith(_sqliteHeader);
    } finally {
      raf.closeSync();
    }
  }

  /// Converts a database written by a build that had no key into an encrypted
  /// one, in place, using SQLCipher's own export.
  ///
  /// The plaintext original is kept as `<path>.plaintext.bak` -- never deleted
  /// here, because a migration that loses company data to tidy up after itself
  /// is worse than the residue. Whoever runs this deletes that file once the
  /// app opens the encrypted one, and should say so.
  static void encryptExistingPlaintext({required String path, required String key}) {
    if (key.isEmpty) throw ArgumentError.value(key, 'key', 'must not be empty');
    requireSqlCipher();
    if (!_isPlaintextFile(path)) {
      throw StoreKeyException('$path is not a plaintext SQLite database, so there is nothing to convert.');
    }
    final target = '$path.encrypted';
    final escapedKey = key.replaceAll("'", "''");
    final escapedTarget = target.replaceAll("'", "''");
    final db = sqlite3.open(path);
    try {
      db.execute("ATTACH DATABASE '$escapedTarget' AS encrypted KEY '$escapedKey'");
      db.select("SELECT sqlcipher_export('encrypted')");
      db.execute('DETACH DATABASE encrypted');
    } finally {
      db.dispose();
    }
    final check = sqlite3.open(target);
    try {
      check.execute("PRAGMA key = '$escapedKey'");
      check.select('SELECT count(*) FROM sqlite_master');
    } finally {
      check.dispose();
    }
    File(path).renameSync('$path.plaintext.bak');
    File(target).renameSync(path);
  }

  /// The columns this build reads or writes that a file must already have.
  ///
  /// Only the ones that predate the stamp are listed: a column this build adds
  /// itself is added by [_ensureColumn] and its absence is normal.
  static const requiredColumns = <String, Set<String>>{
    'meta': {'key', 'value'},
    'entity': {'entity_type', 'entity_id', 'version', 'updated_at', 'data', 'hidden'},
    'task': {
      'task_id',
      'title',
      'description',
      'status',
      'due_date',
      'performer_user_id',
      'project_id',
      'stage_id',
      'server_version',
      'sync_state',
      'sync_note',
      'server_data',
      'local_updated_at',
      'hidden',
    },
    'outbox': {
      'op_id',
      'entity_type',
      'entity_id',
      'action',
      'payload',
      'base_version',
      'state',
      'attempts',
      'last_error',
      'server_response',
      'created_at',
    },
  };

  /// Refuses a file whose tables are not the shape this build reads. A table
  /// that is not there at all is fine: [_migrate] creates it.
  void _checkShape() {
    for (final entry in requiredColumns.entries) {
      final exists = _db.select(
        "SELECT name FROM sqlite_master WHERE type = 'table' AND name = ?",
        [entry.key],
      );
      if (exists.isEmpty) continue;
      final present =
          _db.select('PRAGMA table_info(${entry.key})').map((r) => r['name'] as String).toSet();
      final missing = entry.value.difference(present).toList()..sort();
      if (missing.isNotEmpty) throw SchemaMismatchException(table: entry.key, missing: missing);
    }
  }

  /// 0 when the file has no stamp at all (written before the stamp existed),
  /// or no `meta` table yet (a brand new file).
  int _readSchemaVersion() {
    // Two stamps, written together, refused on whichever is higher. `meta` is
    // the one this build has always written; `PRAGMA user_version` is a field
    // in the file header, so it survives a damaged `meta` table. A file from a
    // build that wrote only one of them is still refused correctly.
    final hasMeta = _db.select(
      "SELECT name FROM sqlite_master WHERE type = 'table' AND name = 'meta'",
    );
    final fromMeta = hasMeta.isEmpty ? 0 : int.tryParse(meta('schema_version') ?? '') ?? 0;
    final fromHeader = _db.select('PRAGMA user_version');
    final header = fromHeader.isEmpty ? 0 : (fromHeader.first.values.first as int? ?? 0);
    return fromMeta > header ? fromMeta : header;
  }

  void _writeSchemaVersion() {
    setMeta('schema_version', '$schemaVersion');
    _db.execute('PRAGMA user_version = $schemaVersion');
  }

  /// Opens the file that belongs to [userId], and refuses a file that belongs
  /// to somebody else. The file name is the isolation; this is the check that
  /// a wrong id passed by a caller cannot open another person's data.
  static LocalStore openForAccount({
    required String directory,
    required int userId,
    String? key,
  }) {
    Directory(directory).createSync(recursive: true);
    final store = LocalStore.open(path: accountPath(directory, userId), key: key);
    final owner = store.meta('user');
    if (owner != null && owner.isNotEmpty && owner != '$userId') {
      store.close();
      throw WrongAccountFileException(fileAccount: owner, signedInAccount: userId);
    }
    // Only written when it changes: opening the file must not need a write, or
    // a person whose disk is full could not get back into their own data.
    if (owner != '$userId') store.setMeta('user', '$userId');
    return store;
  }

  void _migrate() {
    _db.execute('PRAGMA journal_mode=WAL');
    _db.execute('''
      CREATE TABLE IF NOT EXISTS meta(key TEXT PRIMARY KEY, value TEXT);
      CREATE TABLE IF NOT EXISTS entity(
        entity_type TEXT NOT NULL, entity_id TEXT NOT NULL,
        version INTEGER, updated_at TEXT, data TEXT, server_data TEXT,
        hidden INTEGER NOT NULL DEFAULT 0,
        PRIMARY KEY(entity_type, entity_id));
      CREATE TABLE IF NOT EXISTS task(
        task_id INTEGER PRIMARY KEY,
        title TEXT, description TEXT, status TEXT, due_date TEXT,
        performer_user_id INTEGER, project_id INTEGER, stage_id INTEGER,
        server_version INTEGER, sync_state TEXT NOT NULL DEFAULT 'synced',
        sync_note TEXT, server_data TEXT, local_updated_at TEXT,
        hidden INTEGER NOT NULL DEFAULT 0);
      CREATE TABLE IF NOT EXISTS outbox(
        op_id TEXT PRIMARY KEY, entity_type TEXT, entity_id TEXT, action TEXT,
        payload TEXT, base_version INTEGER, state TEXT NOT NULL DEFAULT 'pending',
        attempts INTEGER NOT NULL DEFAULT 0, last_error TEXT, server_response TEXT,
        created_at TEXT, confirmed INTEGER NOT NULL DEFAULT 1,
        seq INTEGER NOT NULL DEFAULT 0);
      CREATE INDEX IF NOT EXISTS outbox_state ON outbox(state, created_at);
      CREATE INDEX IF NOT EXISTS outbox_entity ON outbox(entity_type, entity_id);
    ''');
    // The tables the offline pages read, created only if they are not there.
    //
    // Additive on purpose, and [schemaVersion] deliberately does not move: an
    // older build does not know these tables, never reads or writes them, and
    // every table and column it does use is untouched, so it opens this file
    // exactly as it always did. Nothing here drops, renames or rewrites a row
    // that existed before this build ran.
    _db.execute('''
      CREATE TABLE IF NOT EXISTS employee(
        user_id INTEGER PRIMARY KEY, name TEXT, department_id INTEGER, role_id INTEGER,
        job_title TEXT, phone TEXT, is_active INTEGER, is_admin INTEGER, created_at TEXT,
        server_data TEXT, hidden INTEGER NOT NULL DEFAULT 0);
      CREATE TABLE IF NOT EXISTS client(
        client_id INTEGER PRIMARY KEY, name TEXT, tier_id INTEGER, onboarding_status TEXT,
        lifecycle_status TEXT, account_manager_user_id INTEGER, created_at TEXT, phone TEXT,
        address TEXT, email TEXT, is_archived INTEGER, server_data TEXT,
        hidden INTEGER NOT NULL DEFAULT 0);
      CREATE TABLE IF NOT EXISTS service_line(
        service_line_id INTEGER PRIMARY KEY, name TEXT, client_id INTEGER, status TEXT,
        server_data TEXT, hidden INTEGER NOT NULL DEFAULT 0);
      CREATE INDEX IF NOT EXISTS client_status ON client(lifecycle_status, hidden);
      CREATE INDEX IF NOT EXISTS service_line_client ON service_line(client_id, hidden);
    ''');
    // A file written by an earlier build of this engine has the same tables
    // but not the two columns the overlay needs. Adding them keeps the
    // existing rows; an old applied operation simply never overlays again.
    _ensureColumn('entity', 'server_data', 'TEXT');
    _ensureColumn('outbox', 'confirmed', 'INTEGER NOT NULL DEFAULT 1');
    // The queue's own order, independent of the clock. A row written before
    // this column existed takes its rowid, which is the order it was inserted
    // in - the order the queue has always been replayed in.
    _ensureColumn('outbox', 'seq', 'INTEGER NOT NULL DEFAULT 0');
    _db.execute('UPDATE outbox SET seq = rowid WHERE seq = 0');
  }

  void _ensureColumn(String table, String column, String type) {
    final present = _db.select('PRAGMA table_info($table)').any((r) => r['name'] == column);
    if (!present) _db.execute('ALTER TABLE $table ADD COLUMN $column $type');
  }

  bool _closed = false;

  void close() {
    if (_closed) return;
    _closed = true;
    _db.dispose();
  }

  // ----------------------------------------------------------- transactions
  bool _inTransaction = false;

  /// One unit of work. A kill in the middle leaves the file at the state
  /// before it, so a queued write can never be half-saved.
  T _tx<T>(T Function() body) {
    if (_inTransaction) return body();
    _inTransaction = true;
    _db.execute('BEGIN IMMEDIATE');
    try {
      final result = body();
      _db.execute('COMMIT');
      return result;
    } catch (_) {
      try {
        _db.execute('ROLLBACK');
      } catch (_) {
        // the transaction is already gone; the original error is the one to report
      }
      rethrow;
    } finally {
      _inTransaction = false;
    }
  }

  // ---------------------------------------------------------------- meta
  String? meta(String key) {
    final rows = _db.select('SELECT value FROM meta WHERE key = ?', [key]);
    return rows.isEmpty ? null : rows.first['value'] as String;
  }

  void setMeta(String key, String value) =>
      _db.execute('INSERT INTO meta(key, value) VALUES(?, ?) ON CONFLICT(key) DO UPDATE SET value = excluded.value',
          [key, value]);

  // ------------------------------------------------------------- the overlay
  /// The operations whose words the person must still see on the record:
  /// everything the server has not accepted, everything it refused, and
  /// everything it accepted that the server's own copy has not been seen to
  /// contain yet.
  List<OutboxOp> overlayOps(String entityType, String entityId) => _db
      .select(
        'SELECT * FROM outbox WHERE entity_type = ? AND entity_id = ? '
        "AND (state IN ('pending','failed','conflict','rejected') "
        "OR (state IN ('applied','duplicate') AND confirmed = 0)) "
        'ORDER BY seq, rowid',
        [entityType, entityId],
      )
      .map(_opFromRow)
      .toList();

  /// True when the server's row already holds every value this operation
  /// asked for, so the operation no longer needs to be laid over it.
  static bool _satisfied(Map<String, dynamic> changes, Map<String, dynamic> server) =>
      changes.entries.every((entry) => server[entry.key] == entry.value);

  void _confirmOps(String entityType, String entityId, Map<String, dynamic> serverData) {
    for (final op in _db
        .select(
          "SELECT * FROM outbox WHERE entity_type = ? AND entity_id = ? "
          "AND state IN ('applied','duplicate') AND confirmed = 0",
          [entityType, entityId],
        )
        .map(_opFromRow)) {
      if (_satisfied(op.ownChanges, serverData)) {
        _db.execute('UPDATE outbox SET confirmed = 1 WHERE op_id = ?', [op.operationId]);
      }
    }
  }

  /// What this person is shown for one mirrored record: the server's copy,
  /// with their own unaccepted words over it, in the order they wrote them.
  void _refreshEntity(String entityType, String entityId) {
    final rows = _db.select(
      'SELECT hidden, server_data FROM entity WHERE entity_type = ? AND entity_id = ?',
      [entityType, entityId],
    );
    if (rows.isEmpty || (rows.first['hidden'] as int) == 1) return;
    final raw = rows.first['server_data'] as String?;
    if (raw == null) return;
    final server = (jsonDecode(raw) as Map).cast<String, dynamic>();
    final shown = <String, dynamic>{...server};
    for (final op in overlayOps(entityType, entityId)) {
      if (entityType == 'notification' && op.action == 'read') {
        // Read here, not yet read on the server: the badge must not flip back
        // to unread every time a pull arrives first.
        shown['read_at'] = op.createdAt;
      }
      shown.addAll(op.ownChanges);
      // A queued action (a move, a hand-in) has no merged field: this is how
      // the card is drawn where the person sent it while the write waits.
      shown.addAll(op.shownChanges);
    }
    _db.execute(
      'UPDATE entity SET data = ? WHERE entity_type = ? AND entity_id = ?',
      [jsonEncode(shown), entityType, entityId],
    );
  }

  // ---------------------------------------------------------------- mirror
  void upsertEntity(ChangeItem item) {
    if (item.data == null || item.changeKind == 'deleted') {
      // The server says this record is not this person's any more. Blank it
      // now rather than leaving the last copy readable until the next sweep.
      _tx(() => _blankEntity(item.entityType, item.entityId));
      return;
    }
    final data = item.data!;
    _tx(() {
      final json = jsonEncode(data);
      final existing = _db.select(
        'SELECT 1 FROM entity WHERE entity_type = ? AND entity_id = ?',
        [item.entityType, item.entityId],
      );
      if (existing.isEmpty) {
        _db.execute(
          'INSERT INTO entity(entity_type, entity_id, version, updated_at, data, server_data, hidden) '
          'VALUES(?,?,?,?,?,?,0)',
          [item.entityType, item.entityId, item.version, item.updatedAt, json, json],
        );
      } else {
        _db.execute(
          'UPDATE entity SET version = COALESCE(?, version), updated_at = ?, server_data = ?, hidden = 0 '
          'WHERE entity_type = ? AND entity_id = ?',
          [item.version, item.updatedAt, json, item.entityType, item.entityId],
        );
      }
      _confirmOps(item.entityType, item.entityId, data);
      _refreshEntity(item.entityType, item.entityId);
      _syncProjection(item.entityType, item.entityId);
      if (item.entityType == 'task') {
        _storeTaskServerData(item.entityId, data, item.version);
      }
    });
  }

  int? _taskIdOf(String entityId, Map<String, dynamic> data) {
    final parsed = int.tryParse(entityId);
    if (parsed != null) return parsed;
    final inData = data['task_id'];
    return inData is int ? inData : int.tryParse('${inData ?? ''}');
  }

  /// The server's copy of a task, kept apart from what the person is shown.
  void _storeTaskServerData(String entityId, Map<String, dynamic> data, int? version) {
    final taskId = _taskIdOf(entityId, data);
    if (taskId == null) return;
    final json = jsonEncode(data);
    final existing = _db.select('SELECT 1 FROM task WHERE task_id = ?', [taskId]);
    if (existing.isEmpty) {
      _db.execute(
        'INSERT INTO task(task_id, server_version, sync_state, server_data, hidden) VALUES(?,?,?,?,0)',
        [taskId, version, 'synced', json],
      );
    } else {
      _db.execute(
        'UPDATE task SET server_version = COALESCE(?, server_version), server_data = ?, hidden = 0 WHERE task_id = ?',
        [version, json, taskId],
      );
    }
    _refreshTask(taskId);
  }

  /// Recomputes the shown columns of one task from the server's copy and the
  /// operations still standing over it. This is the only place those columns
  /// are written, so no answer from the server can lose a word the person
  /// typed, and no answer can present a refused word as sent.
  void _refreshTask(int taskId) {
    final rows = _db.select('SELECT * FROM task WHERE task_id = ?', [taskId]);
    if (rows.isEmpty) return;
    final row = rows.first;
    if ((row['hidden'] as int) == 1) return; // a blanked row never gets content back
    final raw = row['server_data'] as String?;
    final server = raw == null ? <String, dynamic>{} : (jsonDecode(raw) as Map).cast<String, dynamic>();
    final ops = overlayOps('task', '$taskId');
    final shown = <String, dynamic>{...server};
    for (final op in ops) {
      shown.addAll(op.ownChanges);
    }
    _db.execute(
      'UPDATE task SET title = ?, description = ?, status = ?, due_date = ?, performer_user_id = ?, '
      'project_id = ?, stage_id = ?, sync_state = ?, sync_note = ?, local_updated_at = ? WHERE task_id = ?',
      [
        shown['title'],
        shown['description'],
        shown['status'],
        shown['due_date'],
        shown['performer_user_id'],
        shown['project_id'],
        shown['workflow_stage_instance_id'],
        _deriveState(ops),
        _deriveNote(ops, server),
        DateTime.now().toUtc().toIso8601String(),
        taskId,
      ],
    );
  }

  static String _deriveState(List<OutboxOp> ops) {
    if (ops.any((o) => o.state == 'conflict')) return 'conflict';
    if (ops.any((o) => o.state == 'rejected')) return 'rejected';
    if (ops.any((o) => o.isWaiting)) return 'pending';
    return 'synced';
  }

  /// The note the card shows, in the same shapes the screen already reads:
  /// `{kind: conflict, fields: {...}}`, `{kind: refused, code, values,
  /// message}`, or the plain sentence of a write still waiting.
  static String? _deriveNote(List<OutboxOp> ops, Map<String, dynamic> server) {
    for (final op in ops.reversed) {
      final error = (op.serverResponse?['error'] as Map?)?.cast<String, dynamic>();
      if (op.state == 'conflict') {
        final fields = ((error?['conflicting_fields'] as List?) ?? const []).cast<String>();
        if (fields.isEmpty) {
          return jsonEncode({'kind': 'conflict', 'message': (error?['message'] as String?) ?? ''});
        }
        return jsonEncode({
          'kind': 'conflict',
          'fields': {for (final field in fields) field: server[field]},
        });
      }
      if (op.state == 'rejected') {
        return jsonEncode({
          'kind': 'refused',
          'code': error?['code'],
          'values': (error?['values'] as Map?) ?? const {},
          'message': (error?['message'] as String?) ?? 'the server refused this change',
        });
      }
      if (op.state == 'failed') {
        return op.lastError;
      }
    }
    return null;
  }

  /// Blanks one mirrored record: no content left in the file, only the fact
  /// that it is no longer this person's.
  void _blankEntity(String entityType, String entityId) {
    _db.execute(
      'UPDATE entity SET hidden = 1, data = NULL, server_data = NULL '
      'WHERE entity_type = ? AND entity_id = ?',
      [entityType, entityId],
    );
    if (entityType == 'task') {
      final taskId = int.tryParse(entityId);
      if (taskId != null) _blankTask(taskId);
    }
    _syncProjection(entityType, entityId);
  }

  void _blankTask(int taskId) {
    final rows = _db.select('SELECT sync_state FROM task WHERE task_id = ?', [taskId]);
    if (rows.isEmpty) return;
    final state = rows.first['sync_state'] as String;
    // Keep the state that says "there is still something of yours here", and
    // nothing else: not the title, not the status, not the stage, not the
    // server's copy, not the note that quotes the other person's words.
    final keep = const {'conflict', 'rejected', 'pending', 'failed'}.contains(state) ? state : 'gone';
    _db.execute(
      'UPDATE task SET hidden = 1, title = NULL, description = NULL, status = NULL, due_date = NULL, '
      'performer_user_id = NULL, project_id = NULL, stage_id = NULL, server_data = NULL, sync_note = NULL, '
      'sync_state = ? WHERE task_id = ?',
      [keep, taskId],
    );
  }

  /// Removes from the readable mirror every row of [entityType] that the
  /// server did not return for this person, and blanks its content.
  /// Returns how many were removed and how many came back.
  ///
  /// A row is only put back when there is content to put back; a row whose
  /// data has not arrived yet stays hidden rather than showing up empty.
  ({int removed, int restored}) hideMissing(String entityType, Set<String> visibleIds) {
    return _tx(() {
      var removed = 0;
      var restored = 0;
      for (final row in _db.select(
        'SELECT entity_id, hidden, server_data FROM entity WHERE entity_type = ?',
        [entityType],
      )) {
        final id = row['entity_id'] as String;
        final hidden = (row['hidden'] as int) == 1;
        if (visibleIds.contains(id)) {
          if (hidden && row['server_data'] != null) {
            _db.execute(
              'UPDATE entity SET hidden = 0 WHERE entity_type = ? AND entity_id = ?',
              [entityType, id],
            );
            if (entityType == 'task') {
              final taskId = int.tryParse(id);
              if (taskId != null) {
                _db.execute('UPDATE task SET hidden = 0 WHERE task_id = ?', [taskId]);
                _refreshTask(taskId);
              }
            }
            _syncProjection(entityType, id);
            restored++;
          }
        } else if (!hidden) {
          _blankEntity(entityType, id);
          removed++;
        }
      }
      if (entityType == 'task') {
        // Defensive: a task row with no entity row of its own must not stay
        // visible either. Not counted, so a record is never counted twice.
        for (final row in _db.select('SELECT task_id FROM task WHERE hidden = 0')) {
          final taskId = row['task_id'] as int;
          if (!visibleIds.contains('$taskId')) _blankTask(taskId);
        }
      }
      return (removed: removed, restored: restored);
    });
  }

  List<TaskRow> tasks({bool includeHidden = false}) => _db
      .select('SELECT * FROM task ${includeHidden ? '' : 'WHERE hidden = 0'} ORDER BY task_id')
      .map((r) => TaskRow(
            taskId: r['task_id'] as int,
            title: r['title'] as String?,
            description: r['description'] as String?,
            status: r['status'] as String?,
            dueDate: r['due_date'] as String?,
            stageId: r['stage_id'] as int?,
            syncState: r['sync_state'] as String,
            syncNote: r['sync_note'] as String?,
            hidden: (r['hidden'] as int) == 1,
          ))
      .toList();

  TaskRow? task(int taskId) {
    final rows = _db.select('SELECT * FROM task WHERE task_id = ?', [taskId]);
    if (rows.isEmpty) return null;
    final r = rows.first;
    return TaskRow(
      taskId: r['task_id'] as int,
      title: r['title'] as String?,
      description: r['description'] as String?,
      status: r['status'] as String?,
      dueDate: r['due_date'] as String?,
      stageId: r['stage_id'] as int?,
      syncState: r['sync_state'] as String,
      syncNote: r['sync_note'] as String?,
      hidden: (r['hidden'] as int) == 1,
    );
  }

  // ------------------------------------------- the tables the pages read
  //
  // These are the same records the pull already carries, kept in a shape a
  // page can ask for without a line. Every row is the server's own copy of the
  // record, verbatim: the columns beside `server_data` are a reading of it for
  // ordering and filtering, never a replacement, so a field this build has not
  // heard of still reaches the page that knows it.
  //
  // Visibility works here exactly as it does for the mirror: a record the
  // server stops returning is hidden and its content blanked, and a record it
  // returns again comes back with its content.

  static int? _intIn(Object? value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse('${value ?? ''}');
  }

  static String? _strIn(Object? value) => value == null ? null : '$value';

  static int _boolIn(Object? value) {
    if (value == true) return 1;
    if (value == false) return 0;
    final text = '${value ?? ''}'.toLowerCase();
    return const {'true', '1', 'yes'}.contains(text) ? 1 : 0;
  }

  /// Builds the projections for a file that was written before they existed.
  ///
  /// It asks first and writes only when a row is missing, because opening a
  /// file must not need a write: a person whose disk is full has to be able to
  /// get back into their own work. A backfill that cannot be written is left
  /// for the next pull, and the file opens either way.
  void _backfillProjections() {
    const pending = {
      'employee': 'SELECT count(*) AS n FROM entity e WHERE e.entity_type = ? '
          'AND e.hidden = 0 AND e.server_data IS NOT NULL '
          'AND NOT EXISTS (SELECT 1 FROM employee p WHERE p.user_id = CAST(e.entity_id AS INTEGER))',
      'client': 'SELECT count(*) AS n FROM entity e WHERE e.entity_type = ? '
          'AND e.hidden = 0 AND e.server_data IS NOT NULL '
          'AND NOT EXISTS (SELECT 1 FROM client p WHERE p.client_id = CAST(e.entity_id AS INTEGER))',
      'service': 'SELECT count(*) AS n FROM entity e WHERE e.entity_type = ? '
          'AND e.hidden = 0 AND e.server_data IS NOT NULL '
          'AND NOT EXISTS (SELECT 1 FROM service_line p WHERE p.service_line_id = CAST(e.entity_id AS INTEGER))',
    };
    try {
      for (final entry in pending.entries) {
        final rows = _db.select(entry.value, [entry.key]);
        final count = rows.isEmpty ? 0 : (rows.first['n'] as int? ?? 0);
        if (count == 0) continue;
        _tx(() {
          for (final row in _db.select(
            'SELECT entity_id FROM entity WHERE entity_type = ? AND hidden = 0 AND server_data IS NOT NULL',
            [entry.key],
          )) {
            _syncProjection(entry.key, row['entity_id'] as String);
          }
        });
      }
    } catch (_) {
      // A file that cannot take the write is still a file this person can
      // read. The projections are built again on the next pull that lands.
    }
  }

  /// Reads the mirror's copy of one record back into its own table, or blanks
  /// that table's row when the mirror has nothing to show any more.
  void _syncProjection(String entityType, String entityId) {
    if (!projected.contains(entityType)) return;
    final rows = _db.select(
      'SELECT hidden, server_data FROM entity WHERE entity_type = ? AND entity_id = ?',
      [entityType, entityId],
    );
    if (rows.isEmpty) return;
    final raw = rows.first['server_data'] as String?;
    if ((rows.first['hidden'] as int) == 1 || raw == null) {
      _blankProjection(entityType, entityId);
      return;
    }
    _project(entityType, entityId, (jsonDecode(raw) as Map).cast<String, dynamic>());
  }

  void _project(String entityType, String entityId, Map<String, dynamic> data) {
    final json = jsonEncode(data);
    switch (entityType) {
      case 'employee':
        final id = _intIn(data['user_id']) ?? _intIn(data['id']) ?? int.tryParse(entityId);
        if (id == null) return;
        _db.execute(
          'INSERT INTO employee(user_id, name, department_id, role_id, job_title, phone, is_active, is_admin, created_at, server_data, hidden) '
          'VALUES(?,?,?,?,?,?,?,?,?,?,0) ON CONFLICT(user_id) DO UPDATE SET '
          'name = excluded.name, department_id = excluded.department_id, role_id = excluded.role_id, '
          'job_title = excluded.job_title, phone = excluded.phone, is_active = excluded.is_active, '
          'is_admin = excluded.is_admin, created_at = excluded.created_at, '
          'server_data = excluded.server_data, hidden = 0',
          [
            id,
            _strIn(data['name']) ?? _strIn(data['full_name']) ?? '',
            _intIn(data['department_id']),
            _intIn(data['organizational_role_id']) ?? _intIn(data['role_id']),
            _strIn(data['job_title']),
            _strIn(data['phone']),
            _boolIn(data['is_active']),
            _boolIn(data['is_technical_administrator']),
            _strIn(data['created_at']),
            json,
          ],
        );
      case 'client':
        final id = _intIn(data['client_id']) ?? _intIn(data['id']) ?? int.tryParse(entityId);
        if (id == null) return;
        _db.execute(
          'INSERT INTO client(client_id, name, tier_id, onboarding_status, lifecycle_status, '
          'account_manager_user_id, created_at, phone, address, email, is_archived, server_data, hidden) '
          'VALUES(?,?,?,?,?,?,?,?,?,?,?,?,0) ON CONFLICT(client_id) DO UPDATE SET '
          'name = excluded.name, tier_id = excluded.tier_id, onboarding_status = excluded.onboarding_status, '
          'lifecycle_status = excluded.lifecycle_status, account_manager_user_id = excluded.account_manager_user_id, '
          'created_at = excluded.created_at, phone = excluded.phone, address = excluded.address, '
          'email = excluded.email, is_archived = excluded.is_archived, '
          'server_data = excluded.server_data, hidden = 0',
          [
            id,
            _strIn(data['name']) ?? '',
            _intIn(data['classification_tier_id']) ?? _intIn(data['tier_id']),
            _strIn(data['onboarding_status']),
            _strIn(data['status']),
            _intIn(data['account_manager_user_id']),
            _strIn(data['created_at']),
            _strIn(data['phone']),
            _strIn(data['address']),
            _strIn(data['email']),
            _boolIn(data['is_archived']),
            json,
          ],
        );
      case 'service':
        final id = _intIn(data['service_line_id']) ?? _intIn(data['id']) ?? int.tryParse(entityId);
        if (id == null) return;
        _db.execute(
          'INSERT INTO service_line(service_line_id, name, client_id, status, server_data, hidden) '
          'VALUES(?,?,?,?,?,0) ON CONFLICT(service_line_id) DO UPDATE SET '
          'name = excluded.name, client_id = excluded.client_id, status = excluded.status, '
          'server_data = excluded.server_data, hidden = 0',
          [
            id,
            _strIn(data['name']) ?? '',
            _intIn(data['client_id']),
            _strIn(data['status']),
            json,
          ],
        );
    }
  }

  /// No content left for a record this person may no longer see: the row stays
  /// as the fact that it is gone, exactly as the mirror does it.
  void _blankProjection(String entityType, String entityId) {
    final id = int.tryParse(entityId);
    if (id == null) return;
    switch (entityType) {
      case 'employee':
        _db.execute(
          'UPDATE employee SET name = NULL, department_id = NULL, role_id = NULL, job_title = NULL, '
          'phone = NULL, is_active = NULL, is_admin = NULL, created_at = NULL, server_data = NULL, hidden = 1 '
          'WHERE user_id = ?',
          [id],
        );
      case 'client':
        _db.execute(
          'UPDATE client SET name = NULL, tier_id = NULL, onboarding_status = NULL, lifecycle_status = NULL, '
          'account_manager_user_id = NULL, created_at = NULL, phone = NULL, address = NULL, email = NULL, '
          'is_archived = NULL, server_data = NULL, hidden = 1 WHERE client_id = ?',
          [id],
        );
      case 'service':
        _db.execute(
          'UPDATE service_line SET name = NULL, client_id = NULL, status = NULL, server_data = NULL, hidden = 1 '
          'WHERE service_line_id = ?',
          [id],
        );
    }
  }

  List<Map<String, dynamic>> _projectedRows(String table, String orderBy) => [
        for (final row in _db.select(
          'SELECT server_data FROM $table WHERE hidden = 0 AND server_data IS NOT NULL ORDER BY $orderBy',
        ))
          (jsonDecode(row['server_data'] as String) as Map).cast<String, dynamic>(),
      ];

  /// The staff directory, as `GET /employees` and `GET /internal/employees`
  /// answer it: one row per person, the server's own fields.
  List<Map<String, dynamic>> employees() => _projectedRows('employee', 'name');

  /// The client book, as `GET /internal/clients` answers it. [status] narrows
  /// it the way the page's own filter does, on the server's `status` field.
  List<Map<String, dynamic>> clients({String? status}) {
    final wanted = (status ?? '').trim().toLowerCase();
    final rows = _projectedRows('client', 'name');
    if (wanted.isEmpty) return rows;
    return [
      for (final row in rows)
        if ('${row['status'] ?? ''}'.toLowerCase() == wanted) row,
    ];
  }

  /// One client, as `GET /internal/clients/{id}` answers it, or null when this
  /// person's mirror does not hold that record.
  Map<String, dynamic>? client(int clientId) {
    final rows = _db.select(
      'SELECT server_data FROM client WHERE client_id = ? AND hidden = 0 AND server_data IS NOT NULL',
      [clientId],
    );
    if (rows.isEmpty) return null;
    return (jsonDecode(rows.first['server_data'] as String) as Map).cast<String, dynamic>();
  }

  /// The service lines, as `GET /service-lines` answers them.
  List<Map<String, dynamic>> serviceLines() => _projectedRows('service_line', 'name');

  /// Whether this file holds any row of [entityType] at all - which is what
  /// tells a page "nothing here yet" apart from "this is not synced to you".
  bool hasProjectedRows(String entityType) {
    final table = switch (entityType) {
      'employee' => 'employee',
      'client' => 'client',
      'service' => 'service_line',
      _ => null,
    };
    if (table == null) return false;
    final rows = _db.select('SELECT count(*) AS n FROM $table WHERE hidden = 0');
    return rows.isNotEmpty && (rows.first['n'] as int? ?? 0) > 0;
  }

  // ---------------------------------------------------------------- outbox
  /// Queues one edit of a task. Returns false when the person typed nothing
  /// that differs from what they are already shown, so no empty write is
  /// queued and no operation id is spent.
  ///
  /// `base_values` is what the server is expected to hold for each field when
  /// this write runs: the value an earlier queued write of this person's will
  /// leave there, or the server's own value. That is what lets the server's
  /// three-way merge keep a field someone else changed while applying this
  /// one, and what stops a person's second edit of their own text from being
  /// refused as a conflict with their own first edit.
  bool queueTaskEdit(
    int taskId, {
    String? title,
    String? description,
    String? status,
    required String operationId,
  }) {
    return _tx(() {
      final current = task(taskId);
      if (current == null || current.hidden) {
        throw StateError('task $taskId is not in this person\'s mirror');
      }
      final server = _taskServerData(taskId);
      final chain = <String, dynamic>{};
      for (final op in _db
          .select(
            "SELECT * FROM outbox WHERE entity_type = 'task' AND entity_id = ? "
            "AND state IN ('pending','failed') ORDER BY seq, rowid",
            ['$taskId'],
          )
          .map(_opFromRow)) {
        chain.addAll(op.ownChanges);
      }
      final changes = <String, dynamic>{};
      final baseValues = <String, dynamic>{};
      void consider(String field, String? next, String? shown) {
        if (next == null || next == shown) return;
        changes[field] = next;
        baseValues[field] = chain.containsKey(field) ? chain[field] : server[field];
      }

      consider('title', title, current.title);
      consider('description', description, current.description);
      consider('status', status, current.status);
      if (changes.isEmpty) return false;
      final action = changes.length == 1 && changes.containsKey('status') ? 'transition' : 'update';
      final versionRow = _db.select('SELECT server_version FROM task WHERE task_id = ?', [taskId]).first;
      _db.execute(
        'INSERT INTO outbox(op_id, entity_type, entity_id, action, payload, base_version, state, created_at, '
        'confirmed, seq) VALUES(?,?,?,?,?,?,?,?,0,?)',
        [
          operationId,
          'task',
          '$taskId',
          action,
          jsonEncode({'changes': changes, 'base_values': baseValues}),
          versionRow['server_version'],
          'pending',
          DateTime.now().toUtc().toIso8601String(),
          _nextSeq(),
        ],
      );
      _refreshTask(taskId);
      return true;
    });
  }

  Map<String, dynamic> _taskServerData(int taskId) {
    final rows = _db.select('SELECT server_data FROM task WHERE task_id = ?', [taskId]);
    if (rows.isEmpty || rows.first['server_data'] == null) return const {};
    return (jsonDecode(rows.first['server_data'] as String) as Map).cast<String, dynamic>();
  }

  // ------------------------------------------------- writes on any mirrored row
  /// Queues one write on a mirrored record of any type the server declares it
  /// accepts: a field merge ([changes]) for an update, a route body ([body])
  /// for an action, and [shown] for what the person must see while it waits.
  ///
  /// Returns false when there is nothing to do (the person typed what is
  /// already shown, and the action carries no body), so no operation id is
  /// spent and no empty write is queued. Throws [StateError] when the record
  /// is not in this person's mirror: a write about a record they can no
  /// longer see must not be invented here.
  bool queueEntityWrite(
    String entityType,
    String entityId, {
    required String action,
    Map<String, dynamic> changes = const {},
    Map<String, dynamic>? body,
    Map<String, dynamic>? shown,
    int? baseVersion,
    required String operationId,
  }) {
    return _tx(() {
      final key = _entityKey(entityType, entityId);
      if (key == null) {
        throw StateError('$entityType $entityId is not in this person\'s mirror');
      }
      final server = _entityServerData(entityType, key);
      final chain = <String, dynamic>{};
      for (final op in _db
          .select(
            'SELECT * FROM outbox WHERE entity_type = ? AND entity_id = ? '
            "AND state IN ('pending','failed') ORDER BY seq, rowid",
            [entityType, key],
          )
          .map(_opFromRow)) {
        chain.addAll(op.ownChanges);
      }
      final merged = <String, dynamic>{};
      final baseValues = <String, dynamic>{};
      for (final entry in changes.entries) {
        if (entry.value == server[entry.key]) continue; // already there
        merged[entry.key] = entry.value;
        baseValues[entry.key] = chain.containsKey(entry.key) ? chain[entry.key] : server[entry.key];
      }
      if (merged.isEmpty && body == null) return false;
      _db.execute(
        'INSERT INTO outbox(op_id, entity_type, entity_id, action, payload, base_version, state, created_at, '
        'confirmed, seq) VALUES(?,?,?,?,?,?,?,?,0,?)',
        [
          operationId,
          entityType,
          key,
          action,
          jsonEncode({
            'changes': merged,
            'base_values': baseValues,
            if (body != null) 'body': body,
            if (shown != null && shown.isNotEmpty) 'shown': shown,
          }),
          baseVersion ?? _entityVersion(entityType, key),
          'pending',
          DateTime.now().toUtc().toIso8601String(),
          _nextSeq(),
        ],
      );
      _refreshEntity(entityType, key);
      return true;
    });
  }

  /// The mirror row a write belongs to. Usually the id the caller has; a feed
  /// that keys a workflow row by an id of its own is found through the row's
  /// `workflow_instance_id`, so an overlay can never silently miss the row it
  /// was meant to sit over.
  String? _entityKey(String entityType, String entityId) {
    final direct = _db.select(
      'SELECT 1 FROM entity WHERE entity_type = ? AND entity_id = ?',
      [entityType, entityId],
    );
    if (direct.isNotEmpty) return entityId;
    if (entityType == 'workflow') {
      for (final row in _db.select(
        "SELECT entity_id, data FROM entity WHERE entity_type = 'workflow' AND data IS NOT NULL",
      )) {
        final data = jsonDecode(row['data'] as String) as Map;
        if ('${data['workflow_instance_id']}' == entityId) return row['entity_id'] as String;
      }
    }
    return null;
  }

  Map<String, dynamic> _entityServerData(String entityType, String entityId) {
    final rows = _db.select(
      'SELECT server_data FROM entity WHERE entity_type = ? AND entity_id = ?',
      [entityType, entityId],
    );
    if (rows.isEmpty || rows.first['server_data'] == null) return const {};
    return (jsonDecode(rows.first['server_data'] as String) as Map).cast<String, dynamic>();
  }

  int? _entityVersion(String entityType, String entityId) {
    final rows = _db.select(
      'SELECT version FROM entity WHERE entity_type = ? AND entity_id = ?',
      [entityType, entityId],
    );
    return rows.isEmpty ? null : rows.first['version'] as int?;
  }

  /// The writes standing over one mirrored record, oldest first: what the
  /// card shows as waiting, and what the person may still be waiting on.
  List<OutboxOp> opsForEntity(String entityType, String entityId) {
    final key = _entityKey(entityType, entityId) ?? entityId;
    return _db
        .select(
          'SELECT * FROM outbox WHERE entity_type = ? AND entity_id = ? ORDER BY seq, rowid',
          [entityType, key],
        )
        .map(_opFromRow)
        .toList();
  }

  /// Queues a comment on a task. The text is kept here until the server takes
  /// it; nothing about it depends on being online at the moment it is typed.
  void queueComment(int taskId, String text, {required String operationId}) {
    _db.execute(
      'INSERT INTO outbox(op_id, entity_type, entity_id, action, payload, base_version, state, created_at, seq) '
      'VALUES(?,?,?,?,?,?,?,?,?)',
      [
        operationId,
        'task_comment',
        '$taskId',
        'create',
        jsonEncode({'body': {'text': text}}),
        null,
        'pending',
        DateTime.now().toUtc().toIso8601String(),
        _nextSeq(),
      ],
    );
  }

  /// Queues a leave request. It is the one write that is complete at the
  /// moment it is typed, so it never needs the network to be saved.
  void queueLeaveRequest(String startDate, String endDate, String? reason, {required String operationId}) {
    _db.execute(
      'INSERT INTO outbox(op_id, entity_type, entity_id, action, payload, base_version, state, created_at, seq) '
      'VALUES(?,?,?,?,?,?,?,?,?)',
      [
        operationId,
        'hr_leave_request',
        null,
        'create',
        jsonEncode({
          'body': {'start_date': startDate, 'end_date': endDate, 'reason': reason ?? ''},
        }),
        null,
        'pending',
        DateTime.now().toUtc().toIso8601String(),
        _nextSeq(),
      ],
    );
  }

  List<OutboxOp> leaveRequests() =>
      _db.select("SELECT * FROM outbox WHERE entity_type = 'hr_leave_request' ORDER BY seq DESC").map(_opFromRow).toList();

  /// Comments still waiting for the server, newest last.
  List<OutboxOp> queuedComments() =>
      _db.select("SELECT * FROM outbox WHERE entity_type = 'task_comment' ORDER BY seq").map(_opFromRow).toList();

  // ------------------------------------------------------------ notifications
  /// The notifications this person was sent, newest first. They live in the
  /// generic entity mirror because they are read-only to the client: the only
  /// thing a client may do with one is mark it read.
  List<NotificationRow> notifications({int limit = 200}) {
    final rows = _db.select(
      "SELECT entity_id, data FROM entity WHERE entity_type = 'notification' AND data IS NOT NULL",
    );
    final parsed = <NotificationRow>[];
    for (final row in rows) {
      final data = jsonDecode(row['data'] as String) as Map<String, dynamic>;
      final id = int.tryParse(row['entity_id'] as String) ?? int.tryParse('${data['notification_id']}');
      if (id == null) continue;
      parsed.add(NotificationRow(
        notificationId: id,
        triggerType: (data['trigger_type'] as String?) ?? '',
        relatedTaskId: data['related_task_id'] as int?,
        relatedEscalationId: data['related_escalation_id'] as int?,
        createdAt: (data['created_at'] as String?) ?? '',
        readAt: data['read_at'] as String?,
      ));
    }
    parsed.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return parsed.length > limit ? parsed.sublist(0, limit) : parsed;
  }

  /// Marks a notification read in the mirror straight away, so the person sees
  /// it happen with no line. The queued `notification.read` makes it true on
  /// the server, and the next pull confirms it.
  void markNotificationReadLocal(int notificationId) {
    final rows = _db.select(
      "SELECT data FROM entity WHERE entity_type = 'notification' AND entity_id = ?",
      ['$notificationId'],
    );
    if (rows.isEmpty) return;
    final data = jsonDecode(rows.first['data'] as String) as Map<String, dynamic>;
    data['read_at'] = DateTime.now().toUtc().toIso8601String();
    _db.execute(
      "UPDATE entity SET data = ? WHERE entity_type = 'notification' AND entity_id = ?",
      [jsonEncode(data), '$notificationId'],
    );
  }

  void queueNotificationRead(int notificationId, {required String operationId}) {
    _db.execute(
      'INSERT INTO outbox(op_id, entity_type, entity_id, action, payload, base_version, state, created_at, seq) '
      'VALUES(?,?,?,?,?,?,?,?,?)',
      [
        operationId,
        'notification',
        '$notificationId',
        'read',
        jsonEncode(const {'body': {}}),
        null,
        'pending',
        DateTime.now().toUtc().toIso8601String(),
        _nextSeq(),
      ],
    );
  }

  /// One tap, one unit of work: the row is read here and the write is queued,
  /// or neither happens.
  void markNotificationRead(int notificationId, {required String operationId}) {
    _tx(() {
      queueNotificationRead(notificationId, operationId: operationId);
      markNotificationReadLocal(notificationId);
    });
  }

  // -------------------------------------------------- attendance corrections
  /// A claim about a day's punch. It is queued like a comment, and the
  /// operation id doubles as `client_operation_id` so a replay after a
  /// reconnect cannot become a second request on the server.
  void queueAttendanceCorrection({
    required String workDate,
    String? checkInAt,
    String? checkOutAt,
    required String reason,
    required String operationId,
  }) {
    _db.execute(
      'INSERT INTO outbox(op_id, entity_type, entity_id, action, payload, base_version, state, created_at, seq) '
      'VALUES(?,?,?,?,?,?,?,?,?)',
      [
        operationId,
        'attendance_correction',
        null,
        'create',
        jsonEncode({
          'client_operation_id': operationId,
          'body': {
            'work_date': workDate,
            if (checkInAt != null) 'check_in_at': checkInAt,
            if (checkOutAt != null) 'check_out_at': checkOutAt,
            'reason': reason,
          },
        }),
        null,
        'pending',
        DateTime.now().toUtc().toIso8601String(),
        _nextSeq(),
      ],
    );
  }

  List<OutboxOp> queuedCorrections() => _db
      .select("SELECT * FROM outbox WHERE entity_type = 'attendance_correction' ORDER BY seq DESC")
      .map(_opFromRow)
      .toList();

  /// The person's own requests as the server last described them.
  /// Every mirrored row of one entity type, as the server last sent it.
  ///
  /// The sync feed carries more than tasks and notifications - projects,
  /// employees, monthly plans, stages - and a page that needs a project list or
  /// a person's name has to read the same local copy the sync wrote, not ask the
  /// server again and get a second answer.
  List<Map<String, dynamic>> entitiesOfType(String entityType) {
    final rows = _db.select(
      'SELECT data FROM entity WHERE entity_type = ? AND hidden = 0',
      [entityType],
    );
    final out = <Map<String, dynamic>>[];
    for (final row in rows) {
      final raw = row['data'];
      if (raw is! String || raw.isEmpty) continue;
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) out.add(decoded);
      } on FormatException {
        // A row written by a build that could not encode it is not a reason to
        // fail a page: the next sync replaces it.
        continue;
      }
    }
    return out;
  }

  /// The raw task row the server sent, which is where the fields the board
  /// needs live - the project, the plan month, the performer - that the typed
  /// [TaskRow] does not carry.
  Map<String, dynamic>? taskData(int taskId) {
    final rows = _db.select(
      'SELECT data FROM entity WHERE entity_type = ? AND entity_id = ?',
      ['task', '$taskId'],
    );
    if (rows.isEmpty) return null;
    final raw = rows.first['data'];
    if (raw is! String || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      return decoded is Map<String, dynamic> ? decoded : null;
    } on FormatException {
      return null;
    }
  }

  List<Map<String, dynamic>> serverCorrections() {
    final rows = _db.select(
      "SELECT data FROM entity WHERE entity_type = 'attendance_correction' AND data IS NOT NULL",
    );
    final out = [for (final r in rows) (jsonDecode(r['data'] as String) as Map).cast<String, dynamic>()];
    out.sort((a, b) => '${b['requested_at']}'.compareTo('${a['requested_at']}'));
    return out;
  }

  /// The person's leave requests as the server last described them, with the
  /// decider's note: the answer to "did my request land, and what did they say".
  List<Map<String, dynamic>> serverLeaves() {
    final rows = _db.select(
      "SELECT data FROM entity WHERE entity_type = 'hr_leave_request' AND data IS NOT NULL",
    );
    final out = [for (final r in rows) (jsonDecode(r['data'] as String) as Map).cast<String, dynamic>()];
    out.sort((a, b) => '${b['requested_at']}'.compareTo('${a['requested_at']}'));
    return out;
  }

  List<OutboxOp> queuedOps() => _db
      .select("SELECT * FROM outbox WHERE state IN ('pending','failed') ORDER BY seq")
      .map(_opFromRow)
      .toList();

  /// The writes on one record that the server refused, oldest first. These are
  /// the person's own words, standing over the record until they decide what
  /// to do with them.
  List<OutboxOp> refusedOps(String entityType, String entityId) => _db
      .select(
        'SELECT * FROM outbox WHERE entity_type = ? AND entity_id = ? '
        "AND state IN ('conflict','rejected') ORDER BY seq, rowid",
        [entityType, entityId],
      )
      .map(_opFromRow)
      .toList();

  /// The person gives up on their refused words: they are removed and the
  /// record goes back to showing the server's copy.
  ///
  /// Returns how many refused writes were dropped. The rows are deleted rather
  /// than marked, because every screen that lists outstanding work lists the
  /// outbox: a row left behind would keep showing the person a write that they
  /// have just told the app to forget.
  int takeServerValue(int taskId) {
    return _tx(() {
      final refused = refusedOps('task', '$taskId');
      if (refused.isEmpty) return 0;
      for (final op in refused) {
        _db.execute('DELETE FROM outbox WHERE op_id = ?', [op.operationId]);
      }
      _refreshTask(taskId);
      _refreshEntity('task', '$taskId');
      return refused.length;
    });
  }

  /// The person asks for their refused words to be sent again.
  ///
  /// This is a **new** operation with a **new** operation id, based on what
  /// the server holds *now* rather than on the values the refused attempt was
  /// built from. Re-sending the old id would be answered `duplicate` and the
  /// write would look accepted without ever running; re-using the old base
  /// values would refuse it again for a reason the person has just changed.
  ///
  /// Returns the new operation id, or null when there is nothing to send back
  /// (no refusal on the record, or the record is no longer this person's).
  String? retryRefused(int taskId, {required String operationId}) {
    return _tx(() {
      final refused = refusedOps('task', '$taskId');
      if (refused.isEmpty) return null;
      final current = task(taskId);
      if (current == null || current.hidden) return null; // nothing left to try again
      final server = _taskServerData(taskId);
      final changes = <String, dynamic>{};
      final baseValues = <String, dynamic>{};
      for (final op in refused) {
        for (final entry in op.ownChanges.entries) {
          if (!writableTaskFields.contains(entry.key)) continue;
          // Oldest first, so the person's newest words win.
          changes[entry.key] = entry.value;
          baseValues[entry.key] = server[entry.key];
        }
      }
      if (changes.isEmpty) return null;
      final action = changes.length == 1 && changes.containsKey('status') ? 'transition' : 'update';
      final versionRow = _db.select('SELECT server_version FROM task WHERE task_id = ?', [taskId]).first;
      _db.execute(
        'INSERT INTO outbox(op_id, entity_type, entity_id, action, payload, base_version, state, created_at, '
        'confirmed, seq) VALUES(?,?,?,?,?,?,?,?,0,?)',
        [
          operationId,
          'task',
          '$taskId',
          action,
          jsonEncode({'changes': changes, 'base_values': baseValues}),
          versionRow['server_version'],
          'pending',
          DateTime.now().toUtc().toIso8601String(),
          _nextSeq(),
        ],
      );
      for (final op in refused) {
        _db.execute('DELETE FROM outbox WHERE op_id = ?', [op.operationId]);
      }
      _refreshTask(taskId);
      return operationId;
    });
  }

  /// The fields a client may write on a task. Anything else in a payload came
  /// from somewhere else and must not be carried into a retry.
  static const writableTaskFields = {'title', 'description', 'status'};

  List<OutboxOp> allOps() =>
      _db.select('SELECT * FROM outbox ORDER BY seq').map(_opFromRow).toList();

  /// The next position in this PC's queue. It moves forward by one per write
  /// and never looks at the clock, so a clock that steps back cannot reorder
  /// the queue - which would replay an older edit after a newer one and leave
  /// the server holding the older text while the screen shows the newer.
  int _nextSeq() =>
      _db.select('SELECT COALESCE(MAX(seq), 0) + 1 AS n FROM outbox').first['n'] as int;

  OutboxOp _opFromRow(Row row) => OutboxOp(
        operationId: row['op_id'] as String,
        entityType: row['entity_type'] as String,
        // A create has no server id yet; that is a fact, not a missing value.
        entityId: (row['entity_id'] as String?) ?? '',
        action: row['action'] as String,
        payload: jsonDecode(row['payload'] as String) as Map<String, dynamic>,
        baseVersion: row['base_version'] as int?,
        state: row['state'] as String,
        attempts: row['attempts'] as int,
        lastError: row['last_error'] as String?,
        serverResponse: row['server_response'] == null
            ? null
            : jsonDecode(row['server_response'] as String) as Map<String, dynamic>,
        createdAt: (row['created_at'] as String?) ?? '',
        confirmed: (row['confirmed'] as int? ?? 1) == 1,
        seq: (row['seq'] as int?) ?? 0,
      );

  /// Records a write the transport could not deliver. The operation stays
  /// queued with the same operation id, and says how many times it has been
  /// tried, so the person is told it is waiting rather than shown it as sent.
  void recordAttempt(String operationId, String note) {
    _tx(() {
      _db.execute(
        "UPDATE outbox SET attempts = attempts + 1, last_error = ? "
        "WHERE op_id = ? AND state IN ('pending','failed')",
        [note, operationId],
      );
      final row = _db.select('SELECT entity_type, entity_id FROM outbox WHERE op_id = ?', [operationId]);
      if (row.isEmpty) return;
      final entityType = row.first['entity_type'] as String;
      final entityId = (row.first['entity_id'] as String?) ?? '';
      if (entityType == 'task') {
        final taskId = int.tryParse(entityId);
        if (taskId != null) _refreshTask(taskId);
      }
    });
  }

  void recordOutcome(OutboxOp op, MutationOutcome outcome) {
    _tx(() {
      final accepted = outcome.status == 'applied' || outcome.status == 'duplicate';
      final errorText = accepted
          ? null
          : outcome.status == 'failed'
              // A deferred write says a plain sentence; a refusal keeps the
              // server's whole error object so the screen can phrase it.
              ? outcome.message
              : jsonEncode(outcome.error ?? {});
      final data = outcome.data;
      // The operation stops standing over the row only when the server's own
      // copy is in hand and contains it.
      final confirmed = accepted && data != null && _satisfied(op.ownChanges, data) ? 1 : 0;
      _db.execute(
        'UPDATE outbox SET state = ?, attempts = attempts + 1, last_error = ?, server_response = ?, confirmed = ? '
        'WHERE op_id = ?',
        [
          outcome.status,
          errorText,
          jsonEncode({
            'status': outcome.status,
            'server_version': outcome.serverVersion,
            'error': outcome.error,
            'data': data,
          }),
          confirmed,
          op.operationId,
        ],
      );
      // On a conflict the server's row is still the truth about every other
      // field, and it is what the person is shown beside their own words.
      if (data != null && (accepted || outcome.status == 'conflict')) {
        _applyServerRow(op.entityType, op.entityId, data, outcome.serverVersion);
      } else if (op.entityType == 'task') {
        final taskId = int.tryParse(op.entityId);
        if (taskId != null) _refreshTask(taskId);
      }
      _refreshEntity(op.entityType, op.entityId);
    });
  }

  void _applyServerRow(String entityType, String entityId, Map<String, dynamic> data, int? version) {
    if (!mirrored.contains(entityType) || entityId.isEmpty) return;
    final json = jsonEncode(data);
    final existing = _db.select(
      'SELECT 1 FROM entity WHERE entity_type = ? AND entity_id = ?',
      [entityType, entityId],
    );
    if (existing.isEmpty) {
      _db.execute(
        'INSERT INTO entity(entity_type, entity_id, version, updated_at, data, server_data, hidden) '
        'VALUES(?,?,?,?,?,?,0)',
        [entityType, entityId, version, DateTime.now().toUtc().toIso8601String(), json, json],
      );
    } else {
      _db.execute(
        'UPDATE entity SET version = COALESCE(?, version), server_data = ?, hidden = 0 '
        'WHERE entity_type = ? AND entity_id = ?',
        [version, json, entityType, entityId],
      );
    }
    _confirmOps(entityType, entityId, data);
    _refreshEntity(entityType, entityId);
    if (entityType == 'task') _storeTaskServerData(entityId, data, version);
  }

  /// Refused writes about records that are no longer visible: the person
  /// keeps their own words, and nothing else about the record. Driven by the
  /// outbox, so the words survive a sign-out that emptied the mirror.
  List<RefusedRow> refusedAndGone() {
    final out = <RefusedRow>[];
    for (final row in _db.select(
      "SELECT o.entity_id, o.payload, o.last_error, o.state FROM outbox o "
      "WHERE o.entity_type = 'task' AND o.state IN ('conflict','rejected') "
      'ORDER BY o.seq DESC, o.rowid DESC',
    )) {
      final entityId = row['entity_id'] as String?;
      final taskId = entityId == null ? null : int.tryParse(entityId);
      if (taskId == null) continue;
      final taskRow = _db.select('SELECT hidden FROM task WHERE task_id = ?', [taskId]);
      final gone = taskRow.isEmpty || (taskRow.first['hidden'] as int) == 1;
      if (!gone) continue;
      final payload = jsonDecode(row['payload'] as String) as Map<String, dynamic>;
      var reason = row['last_error'] as String? ?? '';
      String? code;
      Map<String, dynamic> values = const {};
      try {
        final parsed = jsonDecode(reason);
        if (parsed is Map) {
          if (parsed['message'] is String) reason = parsed['message'] as String;
          code = parsed['code'] as String?;
          values = ((parsed['values'] as Map?) ?? const {}).cast<String, dynamic>();
        }
      } on FormatException {
        // keep the raw text
      }
      out.add(RefusedRow(
        entityId: taskId,
        ownChanges: ((payload['changes'] as Map?) ?? const {}).cast<String, dynamic>(),
        serverSays: reason,
        serverCode: code,
        serverValues: values,
        state: row['state'] as String,
      ));
    }
    return out;
  }

  /// The stages of the workflows this person can see, in stage order. The
  /// board needs them because a task only carries its stage id.
  List<StageRow> stages() {
    final rows = _db.select(
      "SELECT data FROM entity WHERE entity_type = 'stage' AND hidden = 0 AND data IS NOT NULL",
    );
    final stages = <StageRow>[];
    for (final row in rows) {
      final data = jsonDecode(row['data'] as String) as Map<String, dynamic>;
      stages.add(StageRow(
        stageId: data['stage_instance_id'] as int,
        workflowId: (data['workflow_instance_id'] ?? 0) as int,
        number: (data['stage_number'] ?? 0) as int,
        name: (data['stage_name'] ?? '') as String,
        status: data['stage_status'] as String?,
      ));
    }
    stages.sort((a, b) => a.workflowId == b.workflowId
        ? a.number.compareTo(b.number)
        : a.workflowId.compareTo(b.workflowId));
    return stages;
  }

  /// The posts this person can see, newest first by id, from the mirror.
  ///
  /// A post is the board's card; a task is one person's piece of work inside
  /// one of its stages. The row is read through [PostRow] so the column comes
  /// from `current_stage_instance_id` and nowhere else.
  List<PostRow> posts() {
    final rows = _db.select(
      "SELECT data FROM entity WHERE entity_type = 'workflow' AND hidden = 0 AND data IS NOT NULL",
    );
    final posts = <PostRow>[];
    for (final row in rows) {
      final raw = row['data'];
      if (raw is! String || raw.isEmpty) continue;
      try {
        final decoded = jsonDecode(raw);
        if (decoded is! Map<String, dynamic>) continue;
        final post = PostRow.fromEntity(decoded);
        if (post != null) posts.add(post);
      } on FormatException {
        // A row a broken build could not encode is not a reason to fail the
        // board: the next sync replaces it.
        continue;
      }
    }
    posts.sort((a, b) => b.postId.compareTo(a.postId));
    return posts;
  }

  /// Sign-out on a shared PC: the mirror goes, the outbox stays (it is this
  /// person's unsent work and resumes when they sign in again).
  ///
  /// The pull cursors go with the mirror. Keeping them would tell the next
  /// pull that everything before the cursor is already local, and the mirror
  /// would stay empty until each record happened to change again.
  void wipeMirrorKeepOutbox() {
    _tx(() {
      _db.execute('DELETE FROM task');
      _db.execute('DELETE FROM entity');
      _db.execute("DELETE FROM meta WHERE key IN ('user','last_pull_at')");
      _db.execute("DELETE FROM meta WHERE key LIKE 'cursor:%'");
    });
  }

  int count(String table, {String where = '1=1'}) =>
      _db.select('SELECT count(*) c FROM $table WHERE $where').first['c'] as int;

  /// Test seam: caps how many pages this file may grow to, so a write can be
  /// made to fail with SQLite's own "database or disk is full" the way a full
  /// disk does. Never called by the app.
  void debugMaxPageCount(int pages) =>
      _db.execute('PRAGMA max_page_count = $pages');

  /// Test seam: the page count of the file as it stands, so a test can cap it
  /// at exactly the current size.
  int debugPageCount() => _db.select('PRAGMA page_count').first.values.first as int;
}
