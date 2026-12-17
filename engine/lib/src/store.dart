/// The local database: a mirror of what this person may see, plus the outbox
/// of what they have written and the server has not accepted yet.
///
/// Two rules live here, and they are the reason this class is not just a
/// table wrapper:
///
///  * A write the server has not accepted keeps the person's own value on
///    screen. Pulling the server's copy never overwrites it.
///  * A record the server stops returning for this person is removed from the
///    readable mirror and its content is blanked in the file itself, so it
///    cannot be read by opening the database. Only the person's own unsent
///    text about it survives, in the outbox.
library;

import 'dart:convert';
import 'dart:io';

import 'package:sqlite3/sqlite3.dart';

import 'models.dart';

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

class LocalStore {
  LocalStore._(this._db, this.path);

  final Database _db;
  final String path;

  /// One file per account. A second person signing in on the same PC opens
  /// their own file and can never read the first person's rows.
  static String accountPath(String directory, int userId) => '$directory/client-$userId.db';

  /// Opens (and creates) the local database.
  ///
  /// [key] is the passphrase for SQLCipher. When a key is given but the
  /// SQLite library in this build is not SQLCipher, opening FAILS: a database
  /// that only looks encrypted is worse than one that is honestly not.
  static LocalStore open({required String path, String? key}) {
    final db = sqlite3.open(path);
    if (key != null && key.isNotEmpty) {
      final escaped = key.replaceAll("'", "''");
      db.execute("PRAGMA key = '$escaped'");
      final version = db.select('PRAGMA cipher_version');
      if (version.isEmpty || (version.first.values.first as String?)?.isEmpty != false) {
        db.dispose();
        throw StateError(
            'SQLCipher is not available in this build, so this database cannot be encrypted. '
            'Refusing to open it as if it were.');
      }
    }
    final store = LocalStore._(db, path);
    store._migrate();
    return store;
  }

  static LocalStore openForAccount({
    required String directory,
    required int userId,
    String? key,
  }) {
    Directory(directory).createSync(recursive: true);
    return LocalStore.open(path: accountPath(directory, userId), key: key);
  }

  void _migrate() {
    _db.execute('PRAGMA journal_mode=WAL');
    _db.execute('''
      CREATE TABLE IF NOT EXISTS meta(key TEXT PRIMARY KEY, value TEXT);
      CREATE TABLE IF NOT EXISTS entity(
        entity_type TEXT NOT NULL, entity_id TEXT NOT NULL,
        version INTEGER, updated_at TEXT, data TEXT,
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
        created_at TEXT);
      CREATE INDEX IF NOT EXISTS outbox_state ON outbox(state, created_at);
    ''');
  }

  bool _closed = false;

  void close() {
    if (_closed) return;
    _closed = true;
    _db.dispose();
  }

  // ---------------------------------------------------------------- meta
  String? meta(String key) {
    final rows = _db.select('SELECT value FROM meta WHERE key = ?', [key]);
    return rows.isEmpty ? null : rows.first['value'] as String;
  }

  void setMeta(String key, String value) =>
      _db.execute('INSERT INTO meta(key, value) VALUES(?, ?) ON CONFLICT(key) DO UPDATE SET value = excluded.value',
          [key, value]);

  // ---------------------------------------------------------------- mirror
  bool _hasOpenOp(String entityType, String entityId) {
    final rows = _db.select(
      "SELECT count(*) c FROM outbox WHERE entity_type = ? AND entity_id = ? "
      "AND state IN ('pending','failed','conflict','rejected')",
      [entityType, entityId],
    );
    return (rows.first['c'] as int) > 0;
  }

  void upsertEntity(ChangeItem item) {
    final data = item.data == null ? null : jsonEncode(item.data);
    final existing = _db.select(
      'SELECT 1 FROM entity WHERE entity_type = ? AND entity_id = ?',
      [item.entityType, item.entityId],
    );
    if (existing.isEmpty) {
      _db.execute(
        'INSERT INTO entity(entity_type, entity_id, version, updated_at, data, hidden) VALUES(?,?,?,?,?,0)',
        [item.entityType, item.entityId, item.version, item.updatedAt, data],
      );
    } else if (_hasOpenOp(item.entityType, item.entityId)) {
      // Keep the person's own value; only the server's version moves.
      _db.execute(
        'UPDATE entity SET version = ?, updated_at = ?, hidden = 0 WHERE entity_type = ? AND entity_id = ?',
        [item.version, item.updatedAt, item.entityType, item.entityId],
      );
    } else {
      _db.execute(
        'UPDATE entity SET version = ?, updated_at = ?, data = ?, hidden = 0 '
        'WHERE entity_type = ? AND entity_id = ?',
        [item.version, item.updatedAt, data, item.entityType, item.entityId],
      );
    }
    if (item.entityType == 'task' && item.data != null) {
      _projectTask(item.data!, item.version, keepLocal: _hasOpenOp('task', item.entityId));
    }
  }

  void _projectTask(Map<String, dynamic> data, int? version, {required bool keepLocal}) {
    final taskId = data['task_id'] as int;
    final serverJson = jsonEncode(data);
    final existing = _db.select('SELECT 1 FROM task WHERE task_id = ?', [taskId]);
    if (existing.isEmpty) {
      _db.execute(
        'INSERT INTO task(task_id, title, description, status, due_date, performer_user_id, project_id, stage_id, '
        'server_version, sync_state, server_data, local_updated_at, hidden) '
        'VALUES(?,?,?,?,?,?,?,?,?,?,?,?,0)',
        [
          taskId,
          data['title'],
          data['description'],
          data['status'],
          data['due_date'],
          data['performer_user_id'],
          data['project_id'],
          data['workflow_stage_instance_id'],
          version,
          'synced',
          serverJson,
          DateTime.now().toUtc().toIso8601String(),
        ],
      );
      return;
    }
    if (keepLocal) {
      _db.execute(
        'UPDATE task SET server_version = ?, server_data = ?, hidden = 0 WHERE task_id = ?',
        [version, serverJson, taskId],
      );
      return;
    }
    _db.execute(
      'UPDATE task SET title = ?, description = ?, status = ?, due_date = ?, performer_user_id = ?, project_id = ?, '
      'stage_id = ?, server_version = ?, server_data = ?, hidden = 0, local_updated_at = ? WHERE task_id = ?',
      [
        data['title'],
        data['description'],
        data['status'],
        data['due_date'],
        data['performer_user_id'],
        data['project_id'],
        data['workflow_stage_instance_id'],
        version,
        serverJson,
        DateTime.now().toUtc().toIso8601String(),
        taskId,
      ],
    );
  }

  /// Removes from the readable mirror every row of [entityType] that the
  /// server did not return for this person, and blanks its content.
  /// Returns how many were removed and how many came back.
  ({int removed, int restored}) hideMissing(String entityType, Set<String> visibleIds) {
    var removed = 0;
    var restored = 0;
    for (final row in _db.select(
      'SELECT entity_id, hidden FROM entity WHERE entity_type = ?',
      [entityType],
    )) {
      final id = row['entity_id'] as String;
      final hidden = (row['hidden'] as int) == 1;
      if (visibleIds.contains(id)) {
        if (hidden) {
          _db.execute(
            'UPDATE entity SET hidden = 0 WHERE entity_type = ? AND entity_id = ?',
            [entityType, id],
          );
          restored++;
        }
      } else {
        _db.execute(
          'UPDATE entity SET hidden = 1, data = NULL WHERE entity_type = ? AND entity_id = ?',
          [entityType, id],
        );
        if (!hidden) removed++;
      }
    }
    if (entityType == 'task') {
      for (final row in _db.select('SELECT task_id, sync_state, hidden FROM task')) {
        final taskId = row['task_id'] as int;
        final state = row['sync_state'] as String;
        final hidden = (row['hidden'] as int) == 1;
        if (visibleIds.contains('$taskId')) {
          if (hidden) {
            _db.execute('UPDATE task SET hidden = 0 WHERE task_id = ?', [taskId]);
            restored++;
          }
        } else {
          // Keep only the state, never the content.
          final keep = const {'conflict', 'rejected', 'pending', 'failed'}.contains(state) ? state : 'gone';
          _db.execute(
            'UPDATE task SET hidden = 1, title = NULL, description = NULL, server_data = NULL, due_date = NULL, '
            'sync_state = ? WHERE task_id = ?',
            [keep, taskId],
          );
          if (!hidden) removed++;
        }
      }
    }
    return (removed: removed, restored: restored);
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

  // ---------------------------------------------------------------- outbox
  void queueTaskEdit(
    int taskId, {
    String? title,
    String? description,
    String? status,
    required String operationId,
  }) {
    final current = task(taskId);
    if (current == null || current.hidden) {
      throw StateError('task $taskId is not in this person\'s mirror');
    }
    final serverRow = _db.select('SELECT server_data FROM task WHERE task_id = ?', [taskId]).first;
    final server = jsonDecode((serverRow['server_data'] as String?) ?? '{}') as Map<String, dynamic>;
    final changes = <String, dynamic>{};
    final baseValues = <String, dynamic>{};
    if (title != null && title != current.title) {
      changes['title'] = title;
      baseValues['title'] = server['title'];
    }
    if (description != null && description != current.description) {
      changes['description'] = description;
      baseValues['description'] = server['description'];
    }
    if (status != null && status != current.status) {
      changes['status'] = status;
      baseValues['status'] = server['status'];
    }
    if (changes.isEmpty) return;
    final action = changes.keys.length == 1 && changes.containsKey('status') ? 'transition' : 'update';
    _db.execute(
      'INSERT INTO outbox(op_id, entity_type, entity_id, action, payload, base_version, state, created_at) '
      'VALUES(?,?,?,?,?,?,?,?)',
      [
        operationId,
        'task',
        '$taskId',
        action,
        jsonEncode({'changes': changes, 'base_values': baseValues}),
        _db.select('SELECT server_version FROM task WHERE task_id = ?', [taskId]).first['server_version'],
        'pending',
        DateTime.now().toUtc().toIso8601String(),
      ],
    );
    final sets = <String>[];
    final params = <Object?>[];
    if (changes.containsKey('title')) {
      sets.add('title = ?');
      params.add(changes['title']);
    }
    if (changes.containsKey('description')) {
      sets.add('description = ?');
      params.add(changes['description']);
    }
    if (changes.containsKey('status')) {
      sets.add('status = ?');
      params.add(changes['status']);
    }
    sets.addAll(["sync_state = 'pending'", 'sync_note = NULL']);
    params.add(taskId);
    _db.execute('UPDATE task SET ${sets.join(', ')} WHERE task_id = ?', params);
  }

  /// Queues a comment on a task. The text is kept here until the server takes
  /// it; nothing about it depends on being online at the moment it is typed.
  void queueComment(int taskId, String text, {required String operationId}) {
    _db.execute(
      'INSERT INTO outbox(op_id, entity_type, entity_id, action, payload, base_version, state, created_at) '
      'VALUES(?,?,?,?,?,?,?,?)',
      [
        operationId,
        'task_comment',
        '$taskId',
        'create',
        jsonEncode({'body': {'text': text}}),
        null,
        'pending',
        DateTime.now().toUtc().toIso8601String(),
      ],
    );
  }

  /// Queues a leave request. It is the one write that is complete at the
  /// moment it is typed, so it never needs the network to be saved.
  void queueLeaveRequest(String startDate, String endDate, String? reason, {required String operationId}) {
    _db.execute(
      'INSERT INTO outbox(op_id, entity_type, entity_id, action, payload, base_version, state, created_at) '
      'VALUES(?,?,?,?,?,?,?,?)',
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
      ],
    );
  }

  List<OutboxOp> leaveRequests() =>
      _db.select("SELECT * FROM outbox WHERE entity_type = 'hr_leave_request' ORDER BY created_at DESC").map(_opFromRow).toList();

  /// Comments still waiting for the server, newest last.
  List<OutboxOp> queuedComments() =>
      _db.select("SELECT * FROM outbox WHERE entity_type = 'task_comment' ORDER BY created_at").map(_opFromRow).toList();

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
      parsed.add(NotificationRow(
        notificationId: int.parse(row['entity_id'] as String),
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
      'INSERT INTO outbox(op_id, entity_type, entity_id, action, payload, base_version, state, created_at) '
      'VALUES(?,?,?,?,?,?,?,?)',
      [
        operationId,
        'notification',
        '$notificationId',
        'read',
        jsonEncode(const {'body': {}}),
        null,
        'pending',
        DateTime.now().toUtc().toIso8601String(),
      ],
    );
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
      'INSERT INTO outbox(op_id, entity_type, entity_id, action, payload, base_version, state, created_at) '
      'VALUES(?,?,?,?,?,?,?,?)',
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
      ],
    );
  }

  List<OutboxOp> queuedCorrections() => _db
      .select("SELECT * FROM outbox WHERE entity_type = 'attendance_correction' ORDER BY created_at DESC")
      .map(_opFromRow)
      .toList();

  /// The person's own requests as the server last described them.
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
      .select("SELECT * FROM outbox WHERE state IN ('pending','failed') ORDER BY created_at")
      .map(_opFromRow)
      .toList();

  List<OutboxOp> allOps() =>
      _db.select('SELECT * FROM outbox ORDER BY created_at').map(_opFromRow).toList();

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
      );

  void recordOutcome(OutboxOp op, MutationOutcome outcome) {
    _db.execute(
      'UPDATE outbox SET state = ?, attempts = attempts + 1, last_error = ?, server_response = ? WHERE op_id = ?',
      [
        outcome.status,
        outcome.status == 'applied' || outcome.status == 'duplicate' ? null : jsonEncode(outcome.error ?? {}),
        jsonEncode({
          'status': outcome.status,
          'server_version': outcome.serverVersion,
          'error': outcome.error,
          'data': outcome.data,
        }),
        op.operationId,
      ],
    );
    if (op.entityType != 'task') return; // comments and leave requests have no task row to update
    final taskId = int.tryParse(op.entityId);
    if (taskId == null) return;
    if (outcome.status == 'applied' || outcome.status == 'duplicate') {
      final data = outcome.data;
      if (data != null) {
        _projectTask(data, outcome.serverVersion, keepLocal: false);
      }
      _db.execute("UPDATE task SET sync_state = 'synced', sync_note = NULL WHERE task_id = ?", [taskId]);
    } else if (outcome.status == 'conflict') {
      final server = outcome.data ?? const <String, dynamic>{};
      final fields = outcome.conflictingFields;
      // Structured, so the screen can say it in the person's own language:
      // the engine never bakes a sentence in English into the data.
      final note = fields.isEmpty
          ? jsonEncode({'kind': 'conflict', 'message': outcome.message})
          : jsonEncode({
              'kind': 'conflict',
              'fields': {for (final f in fields) f: server[f]},
            });
      _db.execute("UPDATE task SET sync_state = 'conflict', sync_note = ? WHERE task_id = ?", [note, taskId]);
    } else if (outcome.status == 'rejected') {
      _db.execute("UPDATE task SET sync_state = 'rejected', sync_note = ? WHERE task_id = ?", [
        jsonEncode({
          'kind': 'refused',
          'code': outcome.code,
          'values': outcome.errorValues,
          'message': outcome.message,
        }),
        taskId,
      ]);
    } else {
      _db.execute("UPDATE task SET sync_state = 'pending', sync_note = ? WHERE task_id = ?",
          [outcome.message, taskId]);
    }
  }

  /// Refused writes about records that are no longer visible: the person
  /// keeps their own words, and nothing else about the record.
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

  List<RefusedRow> refusedAndGone() => _db
      .select(
        "SELECT o.entity_id, o.payload, o.last_error, o.state FROM outbox o "
        "JOIN task t ON t.task_id = CAST(o.entity_id AS INTEGER) "
        "WHERE t.hidden = 1 AND o.state IN ('conflict','rejected')",
      )
      .map((r) {
        final payload = jsonDecode(r['payload'] as String) as Map<String, dynamic>;
        var reason = r['last_error'] as String? ?? '';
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
        return RefusedRow(
          entityId: int.parse(r['entity_id'] as String),
          ownChanges: ((payload['changes'] as Map?) ?? const {}).cast<String, dynamic>(),
          serverSays: reason,
          serverCode: code,
          serverValues: values,
          state: r['state'] as String,
        );
      })
      .toList();

  /// Sign-out on a shared PC: the mirror goes, the outbox stays (it is this
  /// person's unsent work and resumes when they sign in again).
  void wipeMirrorKeepOutbox() {
    _db.execute('DELETE FROM task');
    _db.execute('DELETE FROM entity');
    _db.execute("DELETE FROM meta WHERE key IN ('user','last_pull_at')");
  }

  int count(String table, {String where = '1=1'}) =>
      _db.select('SELECT count(*) c FROM $table WHERE $where').first['c'] as int;
}
