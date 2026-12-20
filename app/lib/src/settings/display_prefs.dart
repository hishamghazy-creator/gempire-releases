/// The display choices a person makes on this PC, and where they live.
///
/// The web keeps its own in the browser (`gempire-theme`, and the sleep timer
/// in the app's own storage). A Windows program has no browser storage, so the
/// only key-value store this app already ships is the one behind the PIN
/// record: `flutter_secure_storage`, reached through [KeyValueStore]. It is
/// used here for two booleans and one word, never for a secret, and a device
/// whose store refuses the write keeps working with the choice applied for this
/// session and says it was not saved.
///
/// One instance, because three surfaces ask the same question: the settings
/// page writes it, the workspace reads it to decide whether to disable
/// animations, and the shell reads it to decide how much sync detail the top
/// bar carries.
library;

import 'package:flutter/foundation.dart';

import '../secure_store.dart';

/// Which language the app's own words are drawn in.
///
/// The real answer is this PC's stored choice - the same one the workspace
/// seeds itself from, so a page and the shell cannot disagree. A test replaces
/// this with its own answer, because the real one reaches the OS key store.
bool Function() uiLanguage = () => DisplayPrefs.instance.arabic;

class DisplayPrefs extends ChangeNotifier {
  DisplayPrefs({KeyValueStore? store}) : _store = store ?? OsKeyValueStore();

  /// The app's own copy. A test builds its own with an in-memory store.
  static final DisplayPrefs instance = DisplayPrefs();

  static const _kReduceMotion = 'settings.display.reduce_motion';
  static const _kSyncDiagnostics = 'settings.display.sync_diagnostics';
  static const _kArabic = 'settings.display.arabic';
  static const _kQuickRoutes = 'home.quick.routes';
  static const _kTheme = 'settings.display.theme';

  /// The web's own four quick-access tiles, in its order: نظرة عامة, عملي,
  /// المشاريع, كارت الموظف. The routes are the ones the web sends them to.
  static const defaultQuickRoutes = <String>[
    '/work-station',
    '/my-work',
    '/projects',
    '/my-card',
  ];

  final KeyValueStore _store;

  bool _loaded = false;
  bool _reduceMotion = false;
  bool _syncDiagnostics = false;
  Set<String> _quickRoutes = {...defaultQuickRoutes};
  String _theme = 'dark';
  bool _arabic = false;

  /// True once the store has been read (or has refused to answer). Until then
  /// the defaults above are what the app runs with.
  bool get loaded => _loaded;

  /// Turn the workspace's animations off. Read by the shell around every
  /// screen, so a page that never heard of this setting still honours it.
  bool get reduceMotion => _reduceMotion;

  /// Carry the queue count and the last sync time in the top bar's sync line.
  bool get syncDiagnostics => _syncDiagnostics;

  /// The theme the person chose on the settings page: `light`, `dark` or
  /// `midnight`, the web's own three. The choice is kept here even though this
  /// build ships one palette, so the card can hold the person's answer instead
  /// of forgetting it; the card says in one line that the other two palettes
  /// are not in this build.
  String get themeChoice => _theme;

  /// The tiles on the Home page's quick-access card: the person's own set,
  /// which starts as the web's four. Kept on this PC; the web keeps its own on
  /// the account, and this build has no write for that preference.
  Set<String> get quickRoutes => _quickRoutes;

  /// The workspace's language. False is English, and English is the desktop's
  /// default: a fresh install, and a PC whose store will not answer, opens in
  /// English. The choice is the person's from then on, kept on this PC.
  bool get arabic => _arabic;

  /// Reads the store once. A store that throws (no plugin on this device, a
  /// locked keychain) leaves the defaults in place instead of taking the
  /// window down: a display preference is not worth a crash.
  Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    try {
      _reduceMotion = await _store.read(_kReduceMotion) == '1';
      _syncDiagnostics = await _store.read(_kSyncDiagnostics) == '1';
      _arabic = await _store.read(_kArabic) == '1';
      final savedTheme = await _store.read(_kTheme);
      if (savedTheme != null && savedTheme.isNotEmpty) _theme = savedTheme;
      final savedRoutes = await _store.read(_kQuickRoutes);
      // An empty saved set is a person who removed every tile, not a store
      // that has never been written, so it is kept as it is.
      if (savedRoutes != null) {
        _quickRoutes = savedRoutes
            .split(',')
            .map((route) => route.trim())
            .where((route) => route.isNotEmpty)
            .toSet();
      }
    } catch (_) {
      // keep the defaults
    }
    notifyListeners();
  }

  /// Applies and stores the two checkboxes. Returns false when the choice is
  /// in force for this session but the device would not keep it.
  Future<bool> saveDisplay({required bool reduceMotion, required bool syncDiagnostics}) async {
    _reduceMotion = reduceMotion;
    _syncDiagnostics = syncDiagnostics;
    notifyListeners();
    var kept = true;
    try {
      await _store.write(_kReduceMotion, reduceMotion ? '1' : '0');
      await _store.write(_kSyncDiagnostics, syncDiagnostics ? '1' : '0');
    } catch (_) {
      kept = false;
    }
    return kept;
  }

  /// Applies and stores the chosen theme.
  Future<bool> saveTheme(String theme) async {
    _theme = theme;
    notifyListeners();
    try {
      await _store.write(_kTheme, theme);
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Applies and stores the language. Returns false when the choice is in
  /// force for this session but the device would not keep it: the next start
  /// then comes back in the default, English.
  Future<bool> saveArabic(bool arabic) async {
    _arabic = arabic;
    notifyListeners();
    try {
      await _store.write(_kArabic, arabic ? '1' : '0');
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Applies and stores the quick-access tiles.
  Future<bool> saveQuickRoutes(List<String> routes) async {
    _quickRoutes = routes.toSet();
    notifyListeners();
    try {
      await _store.write(_kQuickRoutes, routes.join(','));
      return true;
    } catch (_) {
      return false;
    }
  }

}
