import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:gempire_sync/gempire_sync.dart';

import 'reconcile.dart';
import 'package:path_provider/path_provider.dart';

import 'secure_store.dart';

typedef StoreOpener = Future<LocalStore> Function(int userId, String? key);
typedef TransportFactory = SyncTransport Function(String baseUrl, String? token);

/// Owns the engine and everything the screens show. One account at a time:
/// signing in as someone else opens that person's own database file.
class AppState extends ChangeNotifier {
  AppState({
    SecureStore? secure,
    StoreOpener? storeOpener,
    TransportFactory? transportFactory,
    String defaultServer = 'https://gempire-api.fastapicloud.dev',
  })  : secure = secure ?? SecureStore(),
        _openStore = storeOpener ?? _defaultStoreOpener,
        _makeTransport = transportFactory ?? _defaultTransport,
        server = defaultServer;

  final SecureStore secure;
  final StoreOpener _openStore;
  final TransportFactory _makeTransport;

  String server;
  Map<String, dynamic>? account;
  LocalStore? _store;
  SyncEngine? _engine;
  Timer? _timer;

  bool busy = false;
  bool online = false;
  String? error;
  String? notice;
  DateTime? lastSync;
  List<TaskRow> tasks = const [];
  List<RefusedRow> refused = const [];
  List<OutboxOp> leaveRequests = const [];
  List<NotificationRow> notifications = const [];
  List<OutboxOp> queuedCorrections = const [];
  List<OutboxOp> queuedWrites = const [];
  List<Map<String, dynamic>> corrections = const [];
  List<Map<String, dynamic>> leaves = const [];
  bool attendanceView = false;
  String? punchMessage;
  List<StageRow> stages = const [];
  bool boardView = true;
  bool notificationsView = false;
  int queued = 0;
  bool locked = true;

  bool get signedIn => account != null;
  bool get ready => _engine != null;
  String get userName => (account?['name'] as String?) ?? '';

  static Future<LocalStore> _defaultStoreOpener(int userId, String? key) async {
    final dir = await getApplicationSupportDirectory();
    return LocalStore.openForAccount(directory: dir.path, userId: userId, key: key);
  }

  static SyncTransport _defaultTransport(String baseUrl, String? token) =>
      HttpSyncTransport(baseUrl: baseUrl, sessionToken: token);

  Future<void> load() async {
    account = await secure.account;
    server = await secure.server ?? server;
    notifyListeners();
  }

  /// Sign in online, once. The session token goes into secure storage; the
  /// password is never kept.
  Future<bool> signIn({required String email, required String password, required String serverAddress}) async {
    await _guard(() async {
      final transport = _makeTransport(serverAddress, null) as HttpSyncTransport;
      final session = await transport.login(email, password);
      await secure.setToken(transport.sessionToken);
      await secure.setServer(serverAddress);
      server = serverAddress;
      account = {
        'user_id': session['user_id'],
        'name': session['name'],
        'email': session['email'],
      };
      await secure.setAccount(account!);
      locked = true;
      notice = 'Signed in. Now choose a PIN for this PC.';
    });
    return error == null && account != null;
  }

  /// First run on this PC: the PIN is chosen, and it is what encrypts the
  /// local database from here on.
  Future<bool> choosePin(String pin) async {
    await _guard(() async {
      final key = await secure.setPin(pin);
      await _open(pin, key);
    });
    return error == null && ready;
  }

  Future<bool> unlock(String pin) async {
    await _guard(() async {
      final key = await secure.unlock(pin);
      if (key == null) {
        throw StateError('That PIN does not open this PC.');
      }
      await _open(pin, key);
    });
    return error == null && ready;
  }

  Future<void> _open(String pin, String key) async {
    final userId = account!['user_id'] as int;
    final store = await _openStore(userId, key);
    _store = store;
    final token = await secure.token;
    _engine = SyncEngine(store: store, transport: _makeTransport(server, token));
    locked = false;
    _refreshFromStore();
    unawaited(syncNow());
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 30), (_) => unawaited(syncNow()));
  }

  /// The moves offered for a status: only what the server says is legal.
  /// Empty means the server sent no graph, so the card offers nothing rather
  /// than guessing and being refused.
  List<String> allowedStatuses(String current) => _engine?.allowedStatuses(current) ?? const [];

  TaskRow? taskById(int taskId) {
    for (final t in tasks) {
      if (t.taskId == taskId) return t;
    }
    return _store?.task(taskId);
  }

  Future<void> requestLeave({required String startDate, required String endDate, String? reason}) async {
    final engine = _engine;
    if (engine == null) return;
    try {
      engine.requestLeave(startDate: startDate, endDate: endDate, reason: reason);
      _refreshFromStore();
      notifyListeners();
      unawaited(syncNow());
    } catch (e) {
      error = '$e';
      notifyListeners();
    }
  }

  int get unreadNotifications => notifications.where((n) => n.unread).length;

  /// Marks one read: the row changes at once, the write queues, and the server
  /// makes it true when the line is back. Idempotent, so a replay is harmless.
  void markNotificationRead(int notificationId) {
    final engine = _engine;
    if (engine == null) {
      notifications = [
        for (final n in notifications)
          if (n.notificationId == notificationId)
            NotificationRow(
              notificationId: n.notificationId,
              triggerType: n.triggerType,
              relatedTaskId: n.relatedTaskId,
              relatedEscalationId: n.relatedEscalationId,
              createdAt: n.createdAt,
              readAt: DateTime.now().toUtc().toIso8601String(),
            )
          else
            n,
      ];
      notifyListeners();
      return;
    }
    try {
      engine.markNotificationRead(notificationId);
      _refreshFromStore();
      notifyListeners();
      unawaited(syncNow());
    } catch (e) {
      error = '$e';
      notifyListeners();
    }
  }

  /// Every write this person made on this task that the server has not
  /// accepted yet: the card shows them so nothing they typed disappears.
  List<OutboxOp> queuedWritesFor(int taskId) => (_store?.allOps() ?? queuedWrites)
      .where((op) =>
          (op.entityType == 'task' && op.entityId == '$taskId') ||
          (op.entityType == 'task_comment' && op.entityId == '$taskId'))
      .where((op) => op.state != 'applied' && op.state != 'duplicate')
      .toList();

  List<OutboxOp> commentsFor(int taskId) =>
      (_store?.queuedComments() ?? const <OutboxOp>[]).where((o) => o.entityId == '$taskId').toList();

  Future<void> addComment(int taskId, String text) async {
    final engine = _engine;
    if (engine == null) return;
    try {
      engine.addComment(taskId, text);
      _refreshFromStore();
      notifyListeners();
      unawaited(syncNow());
    } catch (e) {
      error = '$e';
      notifyListeners();
    }
  }

  void showList() {
    boardView = false;
    notificationsView = false;
    notifyListeners();
  }

  void showBoard() {
    boardView = true;
    notificationsView = false;
    notifyListeners();
  }

  void showNotifications() {
    notificationsView = true;
    notifyListeners();
  }

  void showAttendance() {
    attendanceView = true;
    notificationsView = false;
    notifyListeners();
  }

  /// The punch itself: online only. It never pretends to have landed.
  Future<void> punch({required bool checkIn}) async {
    final engine = _engine;
    if (engine == null) return;
    if (!online) {
      error = null;
      punchMessage = null;
      notifyListeners();
      return;
    }
    try {
      if (checkIn) {
        await engine.punchIn();
      } else {
        await engine.punchOut();
      }
      punchMessage = 'punch-ok';
    } catch (e) {
      error = '$e';
    }
    notifyListeners();
  }

  /// A claim about a day's punch. Queued offline, decided by a coordinator.
  Future<void> requestCorrection({
    required String workDate,
    String? checkInAt,
    String? checkOutAt,
    required String reason,
  }) async {
    final engine = _engine;
    if (engine == null) return;
    try {
      engine.requestAttendanceCorrection(
        workDate: workDate,
        checkInAt: checkInAt,
        checkOutAt: checkOutAt,
        reason: reason,
      );
      _refreshFromStore();
      notifyListeners();
      unawaited(syncNow());
    } catch (e) {
      error = '$e';
      notifyListeners();
    }
  }

  Future<void> syncNow() async {
    final engine = _engine;
    if (engine == null || busy) return;
    busy = true;
    error = null;
    notifyListeners();
    try {
      online = await engine.online();
      if (online) {
        await engine.sync();
        lastSync = DateTime.now();
      }
    } on SyncAuthException {
      locked = true;
      error = 'Your session expired. Sign in again; nothing queued was lost.';
      _timer?.cancel();
    } catch (e) {
      error = '$e';
    } finally {
      busy = false;
      _refreshFromStore();
      notifyListeners();
    }
  }

  /// Saves first, queues, and asks for a push straight away (which does
  /// nothing when offline -- the write stays queued).
  Future<void> editTask(int taskId, {String? title, String? status}) async {
    final engine = _engine;
    if (engine == null) return;
    try {
      engine.editTask(taskId, title: title, status: status);
      _refreshFromStore();
      notifyListeners();
      unawaited(syncNow());
    } catch (e) {
      error = '$e';
      notifyListeners();
    }
  }

  /// Test seam: puts the screen into a known state without a server.
  @visibleForTesting
  void seed({
    List<TaskRow>? tasks,
    List<RefusedRow>? refused,
    List<StageRow>? stages,
    List<OutboxOp>? leaveRequests,
    List<NotificationRow>? notifications,
    List<OutboxOp>? queuedCorrections,
    List<OutboxOp>? queuedWrites,
    List<Map<String, dynamic>>? corrections,
    List<Map<String, dynamic>>? leaves,
    bool? online,
    int? queued,
    DateTime? lastSync,
    String? userName,
    bool locked = false,
  }) {
    this.tasks = tasks ?? this.tasks;
    this.refused = refused ?? this.refused;
    this.stages = stages ?? this.stages;
    this.leaveRequests = leaveRequests ?? this.leaveRequests;
    this.notifications = notifications ?? this.notifications;
    this.queuedCorrections = queuedCorrections ?? this.queuedCorrections;
    this.queuedWrites = queuedWrites ?? this.queuedWrites;
    this.corrections = corrections ?? this.corrections;
    this.leaves = leaves ?? this.leaves;
    this.online = online ?? this.online;
    this.queued = queued ?? this.queued;
    this.lastSync = lastSync ?? this.lastSync;
    if (userName != null) account = {'user_id': 1, 'name': userName, 'email': 'x'};
    this.locked = locked;
    // One request, one row: a seeded request the server already answered is
    // shown as that answer, not as a second waiting row.
    this.leaveRequests = _reconcileLeaves(this.leaveRequests, this.leaves);
    this.queuedCorrections = _reconcileCorrections(this.queuedCorrections, this.corrections);
    notifyListeners();
  }

  /// A queued request the server already has a row for is that row, not a
  /// second request waiting to go.
  List<OutboxOp> _reconcileLeaves(List<OutboxOp> ops, List<Map<String, dynamic>> rows) => reconcileRequests(
        ops,
        rows,
        rowKey: (row) => leaveKey(row['start_date'] as String?, row['end_date'] as String?, row['reason'] as String?),
        opKey: (op) {
          final body = (op.payload['body'] as Map?) ?? const {};
          return leaveKey(body['start_date'] as String?, body['end_date'] as String?, body['reason'] as String?);
        },
      );

  List<OutboxOp> _reconcileCorrections(List<OutboxOp> ops, List<Map<String, dynamic>> rows) => reconcileRequests(
        ops,
        rows,
        rowKey: (row) => correctionKey(row['work_date'] as String?, row['reason'] as String?),
        opKey: (op) {
          final body = (op.payload['body'] as Map?) ?? const {};
          return correctionKey(body['work_date'] as String?, body['reason'] as String?);
        },
      );

  void _refreshFromStore() {
    final store = _store;
    final engine = _engine;
    if (store == null || engine == null) return;
    tasks = engine.visibleTasks();
    refused = engine.refusedAndGone();
    stages = store.stages();
    leaveRequests = _reconcileLeaves(store.leaveRequests(), leaves);
    notifications = engine.notifications();
    queuedCorrections = _reconcileCorrections(engine.queuedCorrections(), corrections);
    queuedWrites = store.allOps();
    corrections = engine.serverCorrections();
    leaves = engine.serverLeaves();
    queued = store.queuedOps().length;
  }

  Future<void> signOut() async {
    _timer?.cancel();
    _store?.wipeMirrorKeepOutbox();
    _store?.close();
    _store = null;
    _engine = null;
    tasks = const [];
    refused = const [];
    stages = const [];
    leaveRequests = const [];
    notifications = const [];
    queuedCorrections = const [];
    corrections = const [];
    leaves = const [];
    notificationsView = false;
    attendanceView = false;
    queued = 0;
    locked = true;
    await secure.setToken(null);
    await secure.setAccount(null);
    account = null;
    notifyListeners();
  }

  Future<void> _guard(Future<void> Function() body) async {
    busy = true;
    error = null;
    notifyListeners();
    try {
      await body();
    } catch (e) {
      error = e is SyncAuthException ? 'Wrong email or password.' : '$e';
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _store?.close();
    super.dispose();
  }
}
