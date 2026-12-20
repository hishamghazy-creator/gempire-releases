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

  final KeyValueStore _store;

  bool _loaded = false;
  bool _reduceMotion = false;
  bool _syncDiagnostics = false;
  bool _arabic = false;

  /// True once the store has been read (or has refused to answer). Until then
  /// the defaults above are what the app runs with.
  bool get loaded => _loaded;

  /// Turn the workspace's animations off. Read by the shell around every
  /// screen, so a page that never heard of this setting still honours it.
  bool get reduceMotion => _reduceMotion;

  /// Carry the queue count and the last sync time in the top bar's sync line.
  bool get syncDiagnostics => _syncDiagnostics;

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

  /// Applies and stores the language. Returns false when the choice is in force
  /// for this session but the device would not keep it: the next start then
  /// comes back in the default, English.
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
}
