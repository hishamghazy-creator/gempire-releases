/// Everything the settings page reads, writes and reports, kept out of the
/// widgets so each card is a card and not a second data layer.
///
/// The web's page is one Blazor component talking to five endpoints. This is
/// the same five, with the same shapes, read off the live API: the session
/// list, the effective communication policy, the company's sleep-screen
/// choice, the account's password and its username.
library;

import 'package:flutter/foundation.dart';
import 'package:gempire_sync/gempire_sync.dart';

import '../../app_state.dart';
import '../../page_api.dart';
import '../../settings/display_prefs.dart';
import 'settings_strings.dart';

/// One row of الجلسات النشطة, as the server sends it:
/// `{session_id, user_id, created_at, expires_at, revoked_at, is_current}`.
class SettingsSession {
  const SettingsSession({
    required this.id,
    required this.createdAt,
    required this.expiresAt,
    required this.revokedAt,
    required this.current,
  });

  final int id;
  final DateTime? createdAt;
  final DateTime? expiresAt;
  final DateTime? revokedAt;
  final bool current;

  bool get revoked => revokedAt != null;

  static SettingsSession? tryFromJson(Object? raw) {
    if (raw is! Map) return null;
    final id = raw['session_id'];
    if (id is! int) return null;
    return SettingsSession(
      id: id,
      createdAt: DateTime.tryParse('${raw['created_at'] ?? ''}'),
      expiresAt: DateTime.tryParse('${raw['expires_at'] ?? ''}'),
      revokedAt: DateTime.tryParse('${raw['revoked_at'] ?? ''}'),
      current: raw['is_current'] == true,
    );
  }
}

class SettingsController extends ChangeNotifier {
  SettingsController({required this.app, this.api, DisplayPrefs? prefs})
    : prefs = prefs ?? DisplayPrefs.instance;

  final AppState app;

  /// Null when there is no session behind the PIN. The page still draws: every
  /// fact that lives on this PC is real without it, and the two server cards
  /// say they could not be read.
  final PageApi? api;
  final DisplayPrefs prefs;

  /// The account whose sessions are listed. The transport already scopes every
  /// call to the signed-in session; this id only names the row set, and it
  /// comes from the signed-in account rather than from a guess.
  int get userId => (app.account?['user_id'] as int?) ?? 0;

  String get userName => (app.account?['name'] as String?) ?? '';
  String get userEmail => (app.account?['email'] as String?) ?? '';

  // الجلسات النشطة
  List<SettingsSession> sessions = const [];
  bool sessionsLoading = false;
  String? sessionsNote;

  // سياستك الفعلية
  Map<String, dynamic>? policyValues;
  bool policyLoading = false;
  String? policyNote;

  /// The company's sleep-screen choice: `animation_code` from
  /// `/internal/sleep-screen` (`aurora`, `orbit`, `stars`, `clock`, or `image`).
  String? sleepStyle;

  // تغيير كلمة المرور / اسم المستخدم
  String? passwordNote;
  bool passwordBusy = false;
  String? usernameNote;
  bool usernameBusy = false;

  // تفضيلات العرض المحلية
  String? prefsNote;

  /// True when the last local save reached the device's key-value store.
  bool prefsKept = true;

  int get idleMinutes => app.idleLock.timeout.inMinutes;
  bool get idleEnabled => app.idleLock.timeout > Duration.zero;

  Future<void> loadAll() async {
    await Future.wait([loadSessions(), loadPolicy(), loadSleepStyle()]);
  }

  Future<void> loadSessions() async {
    final api = this.api;
    sessionsLoading = true;
    notifyListeners();
    if (api == null) {
      sessionsLoading = false;
      sessionsNote = _noSession();
      notifyListeners();
      return;
    }
    final result = await api.get('/internal/employees/$userId/sessions');
    sessionsLoading = false;
    if (result.kind == ApiResultKind.ok) {
      final rows = result.list ?? const [];
      sessions = [for (final row in rows) SettingsSession.tryFromJson(row)].whereType<SettingsSession>().toList();
      sessionsNote = null;
    } else {
      sessionsNote = failureText(result);
    }
    notifyListeners();
  }

  Future<void> loadPolicy() async {
    final api = this.api;
    policyLoading = true;
    notifyListeners();
    if (api == null) {
      policyLoading = false;
      policyNote = _noSession();
      notifyListeners();
      return;
    }
    final result = await api.get('/communications/policies/effective/current');
    policyLoading = false;
    final values = result.kind == ApiResultKind.ok ? (result.map?['values'] as Map?) : null;
    if (values != null) {
      policyValues = values.cast<String, dynamic>();
      policyNote = null;
    } else {
      policyNote = failureText(result);
    }
    notifyListeners();
  }

  Future<void> loadSleepStyle() async {
    final api = this.api;
    if (api == null) return;
    final result = await api.get('/internal/sleep-screen');
    if (result.kind != ApiResultKind.ok) return;
    final map = result.map;
    if (map == null) return;
    sleepStyle = map['animation_code'] as String? ?? map['kind'] as String?;
    notifyListeners();
  }

  /// One row's إنهاء الجلسة. The web has no revoke-others endpoint either: the
  /// same call runs per row.
  Future<void> endSession(int sessionId) async {
    final api = this.api;
    if (api == null) return;
    final result = await api.post('/internal/employees/$userId/sessions/$sessionId/revoke');
    // Reload first, then say what happened: the reload clears the note, and a
    // sentence that vanishes the moment the table refreshes is not an answer.
    if (result.kind == ApiResultKind.ok) await loadSessions();
    sessionsNote = result.kind == ApiResultKind.ok ? ArSettings.sessionEnded : failureText(result);
    notifyListeners();
  }

  /// إلغاء كل الجلسات الأخرى: every row that is neither this device nor
  /// already revoked.
  Future<void> endOtherSessions() async {
    final api = this.api;
    if (api == null) return;
    final others = sessions.where((s) => !s.current && !s.revoked).toList();
    if (others.isEmpty) {
      sessionsNote = ArSettings.sessionsNone;
      notifyListeners();
      return;
    }
    var refused = false;
    var failure = '';
    for (final session in others) {
      final result = await api.post('/internal/employees/$userId/sessions/${session.id}/revoke');
      if (result.kind != ApiResultKind.ok) {
        refused = true;
        failure = failureText(result);
        break;
      }
    }
    await loadSessions();
    sessionsNote = refused ? failure : ArSettings.sessionsEnded;
    notifyListeners();
  }

  Future<bool> changePassword({required String current, required String next}) async {
    final api = this.api;
    if (api == null) {
      passwordNote = _noSession();
      notifyListeners();
      return false;
    }
    passwordBusy = true;
    passwordNote = null;
    notifyListeners();
    final result = await api.post(
      '/internal-auth/change-password',
      body: {'current_password': current, 'new_password': next},
    );
    passwordBusy = false;
    final ok = result.kind == ApiResultKind.ok;
    passwordNote = ok
        ? ArSettings.passwordChanged
        : (result.status == 400 ? ArSettings.passwordWrong : failureText(result));
    notifyListeners();
    // The server ends every other session on a password change, so the table
    // is stale the moment this lands.
    if (ok) await loadSessions();
    return ok;
  }

  Future<bool> changeUsername({required String current, required String next}) async {
    final api = this.api;
    if (api == null) {
      usernameNote = _noSession();
      notifyListeners();
      return false;
    }
    usernameBusy = true;
    usernameNote = null;
    notifyListeners();
    final result = await api.put(
      '/internal-auth/username',
      body: {'current_password': current, 'new_username': next},
    );
    usernameBusy = false;
    final ok = result.kind == ApiResultKind.ok;
    usernameNote = ok
        ? ArSettings.usernameChanged
        : (result.status == 400 ? ArSettings.passwordWrong : failureText(result));
    notifyListeners();
    if (ok) await loadSessions();
    return ok;
  }

  /// حفظ التفضيلات المحلية. Applied at once, stored if the device allows it.
  Future<void> saveDisplay({required bool reduceMotion, required bool syncDiagnostics}) async {
    prefsKept = await prefs.saveDisplay(reduceMotion: reduceMotion, syncDiagnostics: syncDiagnostics);
    prefsNote = prefsKept ? ArSettings.prefsSaved : ArSettings.prefsNotKept;
    notifyListeners();
  }

  /// The idle choice, applied to the lock the app already runs and stored for
  /// the next start. Zero means the moon button only.
  Future<void> setIdleMinutes(int minutes) async {
    app.idleLock.timeout = Duration(minutes: minutes);
    final kept = await prefs.saveIdleMinutes(minutes);
    prefsNote = kept ? ArSettings.idleSaved : ArSettings.idleNotKept;
    notifyListeners();
  }

  String _noSession() => app.locked ? ArSettings.appLocked : ArSettings.noConnection;

  /// One sentence for anything the server said no to, in the words the rest of
  /// the desktop uses. A code this build has never seen still names its status
  /// instead of showing an English sentence to an Arabic screen.
  String failureText(ApiResult result) => switch (result.kind) {
    ApiResultKind.locked => ArSettings.appLocked,
    ApiResultKind.offline => ArSettings.noConnection,
    ApiResultKind.unauthorized => ArSettings.sessionExpired,
    ApiResultKind.notFound => ArSettings.nothingToRead,
    ApiResultKind.failed => switch (result.status) {
      403 => ArSettings.forbidden,
      422 => ArSettings.invalid,
      _ => ArSettings.refused(result.status),
    },
    ApiResultKind.ok => '',
  };
}
