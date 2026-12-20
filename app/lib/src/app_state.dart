import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:gempire_sync/gempire_sync.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import 'data_location.dart';
import 'page_api.dart';
import 'reconcile.dart';

import 'offline_bodies.dart';
import 'secure_store.dart';
import 'shell/web_version.dart';
import 'strings.dart';
import 'updater.dart';

enum UpdatePhase { idle, downloading, verifying, handingOff }

typedef StoreOpener = Future<LocalStore> Function(int userId, String? key);
typedef AccountPathFor = Future<String> Function(int userId);
typedef TransportFactory = SyncTransport Function(String baseUrl, String? token);
typedef PageTransportFactory = ApiTransport Function(String baseUrl, String token);

/// Owns the engine and everything the screens show. One account at a time:
/// signing in as someone else opens that person's own database file.
class AppState extends ChangeNotifier {
  AppState({
    SecureStore? secure,
    StoreOpener? storeOpener,
    TransportFactory? transportFactory,
    PageTransportFactory? pageTransportFactory,
    AccountPathFor? accountPathFor,
    String defaultServer = 'https://gempire-api.fastapicloud.dev',
  })  : secure = secure ?? SecureStore(),
        _openStore = storeOpener ?? _defaultStoreOpener,
        _accountPathFor = accountPathFor ?? _defaultAccountPath,
        _makeTransport = transportFactory ?? _defaultTransport,
        _makePageTransport = pageTransportFactory ?? _defaultPageTransport,
        server = defaultServer;

  final SecureStore secure;
  final StoreOpener _openStore;

  /// Where this account's file lives. The opener and the recovery path both
  /// ask this, so they cannot disagree about the file: a recovery that looked
  /// for it through an open store would find nothing exactly when the open is
  /// what failed, which is the only time the recovery runs.
  final AccountPathFor _accountPathFor;
  final TransportFactory _makeTransport;
  final PageTransportFactory _makePageTransport;

  String server;

  /// The session the page transport carries, kept here as well so a file tile
  /// reads a stored file with exactly the identity that listed it. Null before
  /// sign-in: nothing is fetched, and a tile says nothing rather than guessing.
  String? _sessionToken;
  String? get sessionToken => _sessionToken;
  Map<String, dynamic>? account;
  LocalStore? _store;
  SyncEngine? _engine;
  ApiTransport? _pageTransport;
  PageApi? pageApi;
  LocalStore? _navRefreshStore;
  Future<void>? _navRefresh;
  bool get navLoading => _navRefreshStore != null && navRail.isEmpty;
  Timer? _timer;

  bool busy = false;

  /// The rail the server sends for this person, kept in the local file so the
  /// menu is there with no line. The web, the phone and the PC read the same
  /// endpoint, so a menu item cannot exist on one and not another - but only if
  /// each of them reads the server's copy rather than keeping a list.
  NavRail navRail = NavRail.empty;
  String? webRailVersion;

  /// Which stages carry the two publish transitions, by position in the
  /// workspace's stage template. Empty means nothing lifts and every move is
  /// the Move button.
  /// Publish steps by stage id. Empty, and it stays empty until the template
  /// carries a role per row: the board may not infer which column is review
  /// from its number, because `move_post` on the server is the rule and it does
  /// not count positions. See [kBoardDragEnabled].
  Map<int, BoardPublishStep> publishSteps = const {};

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

  /// True once the PIN has opened this PC's file in this run.
  ///
  /// The person asked for one sign-in per run: after the PIN has opened the
  /// file, nothing puts the program back behind the gate on its own - not
  /// idleness, not the machine sleeping, not the window going away, not a
  /// session the server refused. The file stays encrypted at rest either way;
  /// what this keeps is the key in the process until the program ends, the
  /// person locks it with the moon button, or someone signs out.
  bool _unlockedThisRun = false;
  bool get unlockedThisRun => _unlockedThisRun;

  /// The server refused the session while the file stayed open. Server reads
  /// and writes stop; the page on screen stays where it is, drawn from the
  /// encrypted file, and the workspace bar offers the way back.
  bool sessionExpired = false;

  /// The sign-in screen is showing over an open file because the session
  /// expired. Signing in again as the same person returns to the same page
  /// without the PIN, because the file never closed.
  bool signingIn = false;

  /// Set when this PC's file cannot be opened by this build at all: it was
  /// written by a newer version, or its tables no longer have the columns this
  /// version reads. The file is left exactly as it was, so this is a gate, not
  /// a loss, and the screen says so.
  /// The update the app found for itself, if any. Null means either "nothing
  /// newer" or "not checked yet" - the screen shows nothing either way, because
  /// a failed check is not the person's problem.
  UpdateDecision? update;

  /// Set while a package is downloading, 0..1, or null when the size is
  /// unknown.
  double? updateProgress;

  /// Why the last install attempt did not happen, in one Arabic sentence.
  String? updateError;

  UpdatePhase updatePhase = UpdatePhase.idle;
  bool get updateInstalling => updatePhase != UpdatePhase.idle;
  bool updateChecking = false;
  UpdateCancellation? _updateCancellation;
  UpdateDecision? rolledBackUpdate;
  DateTime? lastUpdateCheck;

  /// The updater itself. Created by main() with the build's own version, and
  /// replaceable in a test with a fake transport.
  Updater? updater;

  /// How often a running app looks at the channel. The person works on this
  /// machine all day, so this is a background check, not a poll: six hours, and
  /// once more when the machine wakes up.
  static const Duration updateCheckInterval = Duration(hours: 6);

  /// The desktop update path exists for Windows installs. A test sets this to
  /// true so it can drive the same code on a Linux runner.
  bool updatesEnabled = Platform.isWindows;

  /// Ends the process after the updater has been started. Injectable so a test
  /// can watch the install path without killing its own runner.
  void Function(int code)? exitApp;

  /// One of the four failures that mean "this PC's file cannot be opened by
  /// this build": a newer schema, changed columns, a key that does not open it,
  /// or an earlier build's PIN record. Typed as Exception because the four do
  /// not share a base; the gate switches on the exact type and anything else
  /// falls through to the ordinary error path instead of a confident sentence.
  Exception? fileBlocked;

  /// The local file, for a page that reads the mirror directly (the board's
  /// data port). Null while locked: the key is out of the process then.
  LocalStore? get store => _store;

  /// The sync engine, for the screens that queue a write themselves (the
  /// board's own verbs). Null before an account is open.
  SyncEngine? get engine => _engine;

  bool get signedIn => account != null;
  bool get ready => _engine != null;
  String get userName => (account?['name'] as String?) ?? '';

  /// The signed-in person's canonical tier (owner, operations_manager,
  /// operations_coordinator, account_manager, team_leader, team_member), as
  /// the server resolved it at login. Null on an account saved by an older
  /// build: a missing role is an absent answer, never a guess.
  String? get canonicalTier => (account?['canonical_tier'] as String?);

  /// Coordinator and above: the same set the web and the server call
  /// "management" (r24's ranking).
  bool get isCoordinatorPlus =>
      (account?['is_technical_administrator'] as bool? ?? false) ||
      const {'owner', 'operations_manager', 'operations_coordinator'}
          .contains(canonicalTier);

  /// Where this PC keeps the local database. On Windows that is
  /// `%LOCALAPPDATA%\G-Empire\ERP\data`, not the program folder and not
  /// Roaming - see data_location.dart for why. The legacy location is migrated
  /// once, by copy, before anything opens a database.
  static Future<Directory> _dataDirectory() async {
    final dir = await erpDataDirectory();
    if (Platform.isWindows) {
      await migrateLegacyDatabase(
        legacy: await getApplicationSupportDirectory(),
        target: dir,
      );
    }
    return dir;
  }

  static Future<String> _defaultAccountPath(int userId) async {
    final dir = await _dataDirectory();
    return LocalStore.accountPath(dir.path, userId);
  }

  static Future<LocalStore> _defaultStoreOpener(int userId, String? key) async {
    final dir = await _dataDirectory();
    return LocalStore.openForAccount(directory: dir.path, userId: userId, key: key);
  }

  static SyncTransport _defaultTransport(String baseUrl, String? token) =>
      HttpSyncTransport(baseUrl: baseUrl, sessionToken: token);

  static ApiTransport _defaultPageTransport(String base, String token) =>
      HttpApiTransport(baseUrl: base, sessionToken: token);

  Future<void> load() async {
    account = await secure.account;
    final signedInId = account?['user_id'];
    if (signedInId is int) secure.bindAccount(signedInId);
    server = await secure.server ?? server;
    notifyListeners();
  }

  /// Sign in online, once. The session token goes into secure storage; the
  /// password is never kept.
  ///
  /// Two arrivals here, and they are not the same:
  ///
  ///   * the first sign-in on this PC, and any sign-in by someone whose file is
  ///     not already open. The gate follows, because the file has to be opened
  ///     with that person's PIN;
  ///   * signing in again after the session expired under a file that is still
  ///     open. That person keeps the file, the page and the PIN he already
  ///     gave: only the session changes.
  ///
  /// The second one is fenced to the same account id. A different person must
  /// never inherit an open file - that file is another person's data on this
  /// PC, and it opens with their PIN, not with this session.
  Future<bool> signIn({required String email, required String password, required String serverAddress}) async {
    final openUserId = _store == null ? null : account?['user_id'];
    await _guard(() async {
      final transport = _makeTransport(serverAddress, null) as HttpSyncTransport;
      final session = await transport.login(email, password);
      await secure.setToken(transport.sessionToken);
      await secure.setServer(serverAddress);
      server = serverAddress;
      // The role is on the wire already: the login reply carries
      // canonical_tier and is_technical_administrator, and this map used to
      // drop both, which is why the client could not tell an owner from a
      // designer (worker 6, 2026-12-19). They are kept with the account so a
      // PIN unlock still knows the role without a fresh login.
      account = {
        'user_id': session['user_id'],
        'name': session['name'],
        'email': session['email'],
        'canonical_tier': session['canonical_tier'],
        'is_technical_administrator': session['is_technical_administrator'] == true,
      };
      await secure.setAccount(account!);
      // The PIN and the database key are per account: two people on one PC must
      // not share a key, and the gate has to ask the new person for their own.
      secure.bindAccount(session['user_id'] as int);
      if (_store != null && _unlockedThisRun && openUserId == session['user_id']) {
        // The same person, back on a file that never closed. No gate, no
        // reopen: the engine and the page transport take the new session and
        // the page he was on keeps drawing.
        _attachSession(session['user_id'] as int, transport.sessionToken);
        sessionExpired = false;
        signingIn = false;
        locked = false;
        notice = null;
        error = null;
        _refreshFromStore();
        unawaited(refreshNavigation());
        unawaited(syncNow());
        return;
      }
      // Someone else signed in while this PC had a file open. That file is not
      // theirs, so it closes before the gate: nothing of the previous person's
      // stays open in this process, and the new person's own file is opened
      // with their own PIN.
      if (_store != null) lockNow();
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
    _attachSession(userId, token);
    locked = false;
    // One unlock per run: attaching a session is not a lock event, and a
    // session the server refused is cleared here rather than emptying the app.
    _unlockedThisRun = true;
    sessionExpired = false;
    signingIn = false;
    if (token != null) {
      final base = server;
      final transport = _makePageTransport(base, token);
      _pageTransport = transport;
      pageApi = PageApi(app: this, transport: transport,
          offline: OfflineBodies(() => _store),
          isCurrent: () => _isNavScope(store, userId, base));
    }
    _refreshFromStore();
    _readCachedNavigation();
    // This lightweight permission read is independent of the data sync.
    unawaited(refreshNavigation());
    // If this run moved the database out of the old folder, say what actually
    // came across - after it is open, counted, not before. One line in
    // %LOCALAPPDATA%\G-Empire\ERP\migration.log, so a missing row is visible
    // the day it happens instead of a week later.
    final moved = DataLocationReport.last;
    if (moved != null && moved.moved) {
      unawaited(() async {
        final dir = await _dataDirectory();
        await DataLocationReport.writeLine(
          dir,
          'moved ${moved.copied} database file(s) from ${moved.keptAt}; '
          'after opening: ${tasks.length} tasks, ${stages.length} stages, '
          '${refused.length} refused writes, ${queued} queued',
        );
      }());
    }
    unawaited(syncNow());
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 30), (_) => unawaited(syncNow()));
  }

  /// Points the engine and the page transport at the file that is already open,
  /// with [token] as the session. Called when a PIN opens the file and when a
  /// session is replaced under a file that never closed (signing in again after
  /// it expired). It never opens or closes the file itself.
  void _attachSession(int userId, String? token) {
    final store = _store;
    if (store == null) return;
    final previous = _pageTransport;
    _sessionToken = token;
    _engine = SyncEngine(store: store, transport: _makeTransport(server, token));
    _pageTransport = null;
    pageApi = null;
    if (token == null) {
      if (previous is HttpApiTransport) previous.close();
      return;
    }
    final base = server;
    final transport = _makePageTransport(base, token);
    _pageTransport = transport;
    pageApi = PageApi(app: this, transport: transport,
        isCurrent: () => _isNavScope(store, userId, base));
    if (previous is HttpApiTransport) previous.close();
  }

  /// Where one stored file is read from, and with which session. One place, so
  /// a tile, the gallery and a download cannot disagree about either.
  String fileUrl(String fileId) {
    final base = server.endsWith('/') ? server.substring(0, server.length - 1) : server;
    return '$base/files/$fileId/download';
  }

  Map<String, String> get fileHeaders =>
      {if (_sessionToken != null) 'cookie': 'internal_session=$_sessionToken'};

  /// Copies a stored file into this PC's temporary folder and returns the path,
  /// or null when the server did not hand it over. Used to open a file with
  /// whatever program the person's machine has for it.
  Future<String?> downloadFile(String fileId, String filename) async {
    try {
      final response = await http
          .get(Uri.parse(fileUrl(fileId)), headers: fileHeaders)
          .timeout(const Duration(minutes: 10));
      if (response.statusCode != 200) return null;
      final dir = await getTemporaryDirectory();
      final safe = filename.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');
      final out = File('${dir.path}/${fileId}_$safe');
      await out.writeAsBytes(response.bodyBytes, flush: true);
      return out.path;
    } catch (_) {
      return null;
    }
  }

  /// Puts the app back behind the PIN. Closes the database, which drops the key
  /// and the decrypted pages from this process; the file, the queue and the
  /// account stay untouched, so the next PIN opens exactly what was there.
  ///
  /// Only two things call this now: the moon button, which the person pressed,
  /// and signing out. Nothing in the program locks on a timer.
  void lockNow() {
    _clearNavigationScope();
    _timer?.cancel();
    _timer = null;
    _engine = null;
    _store?.close();
    _store = null;
    tasks = const [];
    refused = const [];
    stages = const [];
    leaveRequests = const [];
    notifications = const [];
    queuedCorrections = const [];
    corrections = const [];
    leaves = const [];
    queuedWrites = const [];
    notificationsView = false;
    attendanceView = false;
    locked = true;
    notifyListeners();
  }

  /// Last chance to send what is queued before the window goes away. Best
  /// effort by definition: whatever does not go stays in the queue in the file.
  ///
  /// The window going away is no longer a lock. The program used to close the
  /// database and drop the key here, which is what put the gate back in front of
  /// the person every time he switched to another program; he asked for one
  /// sign-in per run, so this only sends.
  Future<void> pushQueued() async {
    if (_engine != null && !locked) {
      try {
        await syncNow().timeout(const Duration(seconds: 5));
      } catch (_) {
        // the queue keeps it; the next sync tries again
      }
    }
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

  // ------------------------------------------- what a write really did
  /// The writes on this task the server refused and that are still standing
  /// over it: the person's own words, waiting for their decision.
  List<OutboxOp> refusedWritesFor(int taskId) => _engine?.refusedWritesFor(taskId) ?? const [];

  /// The words this PC could not save at all. They exist in memory only, for
  /// as long as the program is open: the screen says exactly that and never
  /// shows them as saved or as waiting for a line.
  List<UnsavedWrite> get unsavedWrites => _engine?.unsavedWrites() ?? const [];

  /// "Try again" for a refusal: the person's words go out as a new operation
  /// built on what the server holds now. Null when there is nothing left to
  /// send back.
  String? retryRefused(int taskId) {
    final engine = _engine;
    if (engine == null) return null;
    try {
      final operationId = engine.retryRefused(taskId);
      _refreshFromStore();
      notifyListeners();
      unawaited(syncNow());
      return operationId;
    } catch (e) {
      error = '$e';
      notifyListeners();
      return null;
    }
  }

  /// "Take the server's": the person gives up on their refused words, and the
  /// task goes back to showing the server's copy.
  int takeServerValue(int taskId) {
    final engine = _engine;
    if (engine == null) return 0;
    try {
      final dropped = engine.takeServerValue(taskId);
      _refreshFromStore();
      notifyListeners();
      return dropped;
    } catch (e) {
      error = '$e';
      notifyListeners();
      return 0;
    }
  }

  /// Tries again to save one of the writes this PC could not keep, now that
  /// there may be room. False means it still cannot be saved.
  bool retryUnsaved(String unsavedId) {
    final engine = _engine;
    if (engine == null) return false;
    try {
      final queued = engine.retryUnsaved(unsavedId);
      _refreshFromStore();
      notifyListeners();
      if (queued) unawaited(syncNow());
      return queued;
    } catch (e) {
      error = '$e';
      notifyListeners();
      return false;
    }
  }

  /// Drops a write the person copied out or gave up on.
  bool discardUnsaved(String unsavedId) {
    final engine = _engine;
    if (engine == null) return false;
    final dropped = engine.discardUnsaved(unsavedId);
    if (dropped) notifyListeners();
    return dropped;
  }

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
  Future<void> punch({required bool checkIn, String? officeCode}) async {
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
        await engine.punchIn(officeCode: officeCode);
      } else {
        await engine.punchOut(officeCode: officeCode);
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
    final store = _store;
    if (engine == null || busy) return;
    // A session the server already refused: there is nothing to send with it,
    // and asking again every thirty seconds is how a dead session turns into a
    // stream of 401s. The queue waits in the file until he signs in again.
    if (sessionExpired) return;
    busy = true;
    error = null;
    notifyListeners();
    try {
      online = await engine.online();
      if (online) {
        await engine.sync();
        lastSync = DateTime.now();
        // The rail and the stage template are not part of the sync feed: they
        // are fetched and cached here, so a PC that loses its line keeps the
        // menu and the publish rule it last saw.
        unawaited(refreshNavigation());
      }
    } on SyncAuthException {
      // The session is dead. The file stays open behind the PIN he already
      // gave: locking here would close the database and put the gate back in
      // front of him, which is exactly what he asked the program to stop doing.
      if (store != null && identical(_engine, engine) && identical(_store, store)) {
        await _expireSession(store);
      }
    } catch (e) {
      error = '$e';
    } finally {
      busy = false;
      _refreshFromStore();
      notifyListeners();
    }
  }

  static String? _navigationCacheKey(String base) {
    final uri = Uri.tryParse(base);
    if (uri == null || uri.host.isEmpty || (uri.scheme != 'https' && uri.scheme != 'http')) return null;
    return 'nav_rail_v3:${uri.origin}';
  }

  bool _isNavScope(LocalStore store, int userId, String base) =>
      !locked && identical(_store, store) && account?['user_id'] == userId && server == base;

  void _clearNavigationScope() {
    navRail = NavRail.empty;
    webRailVersion = null;
    _navRefreshStore = null;
    _navRefresh = null;
    pageApi = null;
    final transport = _pageTransport;
    _pageTransport = null;
    if (transport is HttpApiTransport) transport.close();
  }

  Future<void> _expireSession(LocalStore store) async {
    if (!identical(_store, store)) return;
    if (sessionExpired) return;
    // What a dead session costs, and what it does not.
    //
    // It costs the token: nothing keeps retrying with a session the server has
    // already refused, and the copy in the key store goes with it.
    //
    // It does not cost the page. This used to lock the app, close the database
    // and send the person back to the sign-in screen - losing his place, his
    // open record and the menu - to force a fresh sign-in. The file stays open
    // behind the PIN he already gave, the rail stays, the queue stays, and the
    // workspace bar says what happened and offers the way back. Signing in
    // again as the same person returns him to the same page without the PIN.
    sessionExpired = true;
    signingIn = false;
    _sessionToken = null;
    _navRefreshStore = null;
    _navRefresh = null;
    busy = false;
    error = 'Your session expired. Sign in again; nothing queued was lost.';
    notifyListeners();
    try {
      await secure.setToken(null);
    } catch (_) {
      // A key store that refuses the write does not make the session live
      // again; the next refusal drops it the same way.
    }
    // The navigation cache is left alone on purpose: the menu is the one this
    // account already had, and taking it away would move the person off the
    // page the bar is trying to keep him on.
  }

  /// The expired-session bar's button: the sign-in screen over the open file.
  void requestSignIn() {
    if (!sessionExpired) return;
    signingIn = true;
    notifyListeners();
  }

  /// Back to the page without signing in. The file stays open and readable;
  /// the session is still dead, so the bar stays too.
  void cancelSignIn() {
    if (!signingIn) return;
    signingIn = false;
    notifyListeners();
  }

  /// The rail and the stage template as they were last seen on this PC.
  void _readCachedNavigation() {
    final key = _navigationCacheKey(server);
    final cached = key == null ? null : _store?.meta(key);
    if (cached != null && cached.isNotEmpty) {
      try {
        navRail = NavRail.tryFromCurrentJson(jsonDecode(cached)) ?? NavRail.empty;
      } on FormatException {
        navRail = NavRail.empty;
      }
    } else {
      navRail = NavRail.empty;
    }
    webRailVersion = parseWebVersion({'version': _store?.meta('web_rail_release')});
    // The cached template carries the roles, so the publish steps are rebuilt
    // from it on every open rather than only when a fetch succeeds.
    publishSteps = publishStepsFromRoles(stageTemplateFrom(_cachedTemplate()));
  }

  /// The cached stage template as the endpoint sent it, decoded, or null when
  /// there is no cache. Kept separate so the read path and the fetch path parse
  /// the same bytes the same way.
  Object? _cachedTemplate() {
    final raw = _store?.meta('stage_template');
    if (raw == null || raw.isEmpty) return null;
    try {
      return jsonDecode(raw);
    } on FormatException {
      return null;
    }
  }

  Future<void> refreshWebRailVersion() async {
    final store = _store;
    final user = account?['user_id'];
    final base = server;
    if (store == null || user is! int || !_isNavScope(store, user, base)) return;
    final version = await fetchWebVersion();
    if (version == null || !_isNavScope(store, user, base)) return;
    webRailVersion = version;
    try { store.setMeta('web_rail_release', version); } on Object {
      // The public label can still be displayed if the offline copy is unavailable.
    }
    notifyListeners();
  }

  /// Fetches the rail for this person and the workspace's stage template, and
  /// keeps both in the local file. Never throws: a rail that cannot be fetched
  /// leaves the last one in place, which is the whole point of keeping it.
  Future<void> refreshNavigation() {
    final base = server;
    final userId = account?['user_id'];
    final store = _store;
    final api = pageApi;
    final key = _navigationCacheKey(base);
    if (store == null || api == null || key == null || userId is! int ||
        sessionExpired || !_isNavScope(store, userId, base)) return Future.value();
    if (identical(_navRefreshStore, store) && _navRefresh != null) return _navRefresh!;
    _navRefreshStore = store;
    final current = _refreshNavigationForScope(base, userId, store, api, key);
    _navRefresh = current;
    return current;
  }

  Future<void> _refreshNavigationForScope(String base, int userId, LocalStore store, PageApi api, String key) async {
    try {
      final nav = await api.get('/internal/workspace/nav');
      if (!_isNavScope(store, userId, base)) return;
      if (nav.kind == ApiResultKind.unauthorized) {
        await _expireSession(store);
        return;
      }
      if (nav.ok) {
        final rail = NavRail.tryFromCurrentJson(nav.json);
        if (rail != null) {
          store.setMeta(key, rail.encode());
          navRail = rail;
          notifyListeners();
        }
      }
      final template = await api.get('/production-board/template');
      if (!_isNavScope(store, userId, base)) return;
      if (template.ok && template.json is List) {
        store.setMeta('stage_template', jsonEncode(template.json));
        publishSteps = publishStepsFromRoles(stageTemplateFrom(template.json));
        notifyListeners();
      }
    } on Object {
      // Offline, or a server that does not answer: keep what is cached.
    } finally {
      if (identical(_navRefreshStore, store)) {
        _navRefreshStore = null;
        _navRefresh = null;
        notifyListeners();
      }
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

  /// The PIN record is deliberately NOT deleted here. The queue stays in the
  /// encrypted file, so the key that opens it has to stay derivable; deleting
  /// the record would destroy the person's unsent work. A full wipe is
  /// `SecureStore.forgetEverything`, which is a separate, explicit action.
  Future<void> signOut() async {
    _clearNavigationScope();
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

  /// The last way out of a PC whose local file this build can never open:
  /// throw the local copy away and start again from the server.
  ///
  /// It takes the queue with it - the queue lives in the same file - so the
  /// screen must say that plainly before anyone presses it. The account and
  /// the server address are kept: this is a fresh copy on this PC, not a
  /// sign-out.
  Future<void> startFreshOnThisPc() async {
    _clearNavigationScope();
    final store = _store;
    _timer?.cancel();
    store?.close();
    _store = null;
    _engine = null;
    // Not `store?.path`: this runs when the file could not be opened, so there
    // is no store to ask and the path came back null on exactly the path that
    // matters. It is derived the way the opener derives it.
    final userId = account?['user_id'];
    String? path = store?.path;
    if (path == null && userId is int) {
      try {
        path = await _accountPathFor(userId);
      } catch (_) {
        path = null;
      }
    }
    // The file goes FIRST, and the records only once it is really gone.
    //
    // The other order is worse than doing nothing: a failed delete would leave
    // a file nobody can open and no record to explain it, and the panel would
    // keep saying "start fresh" about a PC that had already been forgotten.
    // The delete fails for ordinary reasons - another copy of the program is
    // open, a backup agent or a virus scanner is reading the file - so the
    // person gets a sentence they can act on and everything stays as it was.
    if (path != null) {
      try {
        for (final suffix in const ['', '-wal', '-shm']) {
          final f = File('$path$suffix');
          if (f.existsSync()) f.deleteSync();
        }
      } on FileSystemException {
        // Nothing has been forgotten, so pressing it again after closing the
        // other program does the whole thing properly.
        locked = true;
        error = Ar.startFreshFileBusy;
        notifyListeners();
        return;
      }
    }
    // Only now. The PIN record goes as well as the legacy one: it was the key
    // to the file just deleted, and keeping it would take the person straight
    // past "choose a new PIN", which is what the panel promises.
    await secure.forgetLegacyRecord();
    await secure.forget();
    tasks = const [];
    refused = const [];
    stages = const [];
    leaveRequests = const [];
    notifications = const [];
    queuedCorrections = const [];
    corrections = const [];
    leaves = const [];
    queued = 0;
    fileBlocked = null;
    // The reason a failed press gave ("close the other copy and try again") is
    // no longer true once it has worked: it must not sit on the panel until the
    // person happens to choose their PIN.
    error = null;
    locked = true;
    notifyListeners();
  }

  /// Looks at the channel and decides. Windows only, never throws, and never
  /// interrupts what the person is doing: a failed check leaves no trace.
  Future<void> checkForUpdates() async {
    final updater = this.updater;
    if (!updatesEnabled || updater == null || updateInstalling || updateChecking) return;
    updateChecking = true;
    notifyListeners();
    try {
      final decision = await updater.check();
      lastUpdateCheck = DateTime.now();
      // A failed automatic check is silent and does not discard a prior offer.
      if (decision.verdict == UpdateVerdict.unreadable || updateInstalling) return;
      update = decision.offersAnUpdate ? decision : null;
      rolledBackUpdate = decision.canOverrideRollback ? decision : null;
    } finally {
      updateChecking = false;
      notifyListeners();
    }
  }

  /// Never called from a check. A manual override installs exactly the skipped
  /// build displayed at the moment of the press, after normal verification.
  Future<void> takeUpdate({bool overrideRollback = false, UpdateManifest? shown}) async {
    final decision = overrideRollback ? rolledBackUpdate : update;
    final updater = this.updater;
    final manifest = decision?.manifest;
    if (manifest == null || updater == null || updateInstalling ||
        (shown != null && !identical(shown, manifest))) {
      return;
    }

    final cancellation = UpdateCancellation();
    _updateCancellation = cancellation;
    updatePhase = UpdatePhase.downloading;
    updateProgress = 0;
    updateError = null;
    notifyListeners();
    try {
      final package = await updater.download(manifest, cancellation: cancellation,
          onProgress: (received, total) {
            updateProgress = total > 0 ? (received / total).clamp(0.0, 1.0).toDouble() : null;
            notifyListeners();
          }, onVerifying: () {
            updatePhase = UpdatePhase.verifying;
            updateProgress = null;
            notifyListeners();
          });
      cancellation.check();
      updatePhase = UpdatePhase.handingOff;
      updateProgress = null;
      notifyListeners();
      await updater.install(package, manifest);
      await Future<void>.delayed(const Duration(milliseconds: 1200));
      (exitApp ?? exit)(0);
    } on UpdateCancelled {
      // Cancellation never runs the installer or changes the person's data.
    } on UpdateVerificationException {
      updateError = Ar.updateHashMismatch;
    } catch (_) {
      updateError = updatePhase == UpdatePhase.handingOff
          ? Ar.updateHandoffFailed : Ar.updateFailed;
    } finally {
      _updateCancellation = null;
      updatePhase = UpdatePhase.idle;
      updateProgress = null;
      notifyListeners();
    }
  }

  void cancelUpdateDownload() {
    if (updatePhase == UpdatePhase.downloading) _updateCancellation?.cancel();
  }

  /// The person said "later". The offer goes away until the next check, and the
  /// version is not asked about again in this run.
  void dismissUpdate() {
    update = null;
    updateError = null;
    notifyListeners();
  }

  Future<void> _guard(Future<void> Function() body) async {
    busy = true;
    error = null;
    notifyListeners();
    try {
      await body();
      fileBlocked = null;
    } on LocalFileUnreadableException catch (e) {
      // Kept as the exception it is, so the gate can say what actually
      // happened instead of printing an English sentence in a snackbar.
      fileBlocked = e;
      error = null;
    } on StoreKeyException catch (e) {
      // The PIN was accepted and this file is not the one it opens.
      fileBlocked = e;
      error = null;
    } on LegacyPinRecordException catch (e) {
      // An earlier build's record is still on this PC.
      fileBlocked = e;
      error = null;
    } catch (e) {
      error = e is SyncAuthException ? 'Wrong email or password.' : '$e';
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _clearNavigationScope();
    _timer?.cancel();
    _store?.close();
    _store = null;
    super.dispose();
  }
}
