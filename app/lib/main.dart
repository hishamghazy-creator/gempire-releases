import 'dart:async';
import 'dart:ffi';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:gempire_sync/gempire_sync.dart';
import 'package:sqlite3/open.dart';

import 'src/app_state.dart';
import 'src/data_location.dart';
import 'src/screens/pin_gate.dart';
import 'src/screens/sign_in.dart';
import 'src/screens/update_screen.dart';
import 'src/settings/display_prefs.dart';
import 'src/shell/desktop_workspace.dart';
import 'src/strings.dart';
import 'src/startup_diagnostics.dart';
import 'src/theme.dart';
import 'src/updater.dart';
import 'src/widgets/file_blocked_frame.dart';
import 'src/widgets/update_banner.dart';

/// The engine talks to SQLite through `package:sqlite3`, which loads the
/// library by name from the system. On Windows the database library ships
/// inside the app (the SQLCipher build), next to the exe, so it has to be
/// opened from there. Without this the app throws the first time it opens the
/// local copy, which is the first thing it does.
///
/// The file name is decided by the SQLCipher plugin, not by us:
/// `sqlcipher_flutter_libs` 0.6.8 compiles SQLCipher as the CMake target
/// `sqlite3`, so what lands next to the exe is `sqlite3.dll`. `sqlcipher.dll`
/// is tried too, so a plugin that renames it later keeps working. When neither
/// is there the app cannot open its database at all, so the error names every
/// path it tried instead of one guess.
void _openLocalDatabaseLibrary() {
  if (!Platform.isWindows) return;
  open.overrideFor(OperatingSystem.windows, _openBundledSqlCipher);
}

DynamicLibrary _openBundledSqlCipher() {
  final appDir = File(Platform.resolvedExecutable).parent.path;
  final tried = <String>[];
  // The app's own folder, by full path, and nothing else. A bare name would go
  // through the Windows search order, which includes the current working
  // directory: launching the app from a folder someone else can write to would
  // load their library, and that library sees the PIN and the database key.
  for (final name in const ['sqlite3.dll', 'sqlcipher.dll']) {
    final path = '$appDir\\$name';
    tried.add(path);
    try {
      return DynamicLibrary.open(path);
    } on ArgumentError {
      continue;
    }
  }
  throw StateError(
    'SQLCipher is missing from this install, so the local copy of the ERP cannot be opened. '
    'Looked for: ${tried.join(', ')}. '
    'Reinstall G-EMPIRE ERP on this PC; the app folder must contain sqlite3.dll.',
  );
}

/// The local file holds company data on a shared PC, so a build that cannot
/// encrypt it does not start at all. Checking here means the person sees it at
/// launch, where a message can still be shown, rather than after signing in.
void _requireEncryptionCapableLibrary() {
  if (!Platform.isWindows) return;
  LocalStore.requireSqlCipher();
}

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  _openLocalDatabaseLibrary();
  _requireEncryptionCapableLibrary();
  runApp(const GempireDesktopApp());
}

class GempireDesktopApp extends StatefulWidget {
  const GempireDesktopApp({super.key, this.app, this.startupHeartbeat});
  final AppState? app;

  @visibleForTesting
  final Future<void> Function()? startupHeartbeat;

  @override
  State<GempireDesktopApp> createState() => _GempireDesktopAppState();
}

class _GempireDesktopAppState extends State<GempireDesktopApp> with WidgetsBindingObserver {
  late final AppState _app = widget.app ?? AppState();
  bool _loaded = false;
  bool _startupStorageFailed = false;
  final _startupDiagnostics = StartupDiagnostics.forWindows();
  Timer? _updateTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // The updater reads the channel; nothing happens without a press on the
    // strip it produces. Windows only, and it never blocks the first screen.
    _app.updater = Updater(
      currentVersion: const String.fromEnvironment('GEMPIRE_VERSION', defaultValue: '0.0.0'),
    );
    unawaited(_load());
  }

  Future<void> _load() async {
    try {
      await _app.load();
      // The display choices this PC keeps are read here, before the workspace
      // is built: the language it opens in and the motion it draws with come
      // from them, and a language read after the first frame would mean the
      // program opened in one language and switched to another in front of him.
      //
      // Bounded on purpose. This is a display preference, and the startup
      // screen must not wait on it: a key store that never answers would leave
      // the window spinning on a spinner forever. After the bound the defaults
      // stand - English, no reduced motion - and the program opens.
      await DisplayPrefs.instance
          .load()
          .timeout(const Duration(seconds: 2), onTimeout: () {});
    } catch (_) {
      // No exception details: secure-storage failures can contain private data.
      unawaited(_startupDiagnostics.record(StartupIssue.storageReadFailed));
      if (mounted) setState(() => _startupStorageFailed = true);
      return;
    }
    if (!mounted) return;
    setState(() => _loaded = true);
    unawaited(_app.checkForUpdates());
    _updateTimer = Timer.periodic(AppState.updateCheckInterval, (_) => unawaited(_app.checkForUpdates()));
    // The recovery panel is not a usable app screen. Schedule only after
    // a successful load, and only if this app is still mounted at the frame.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited((widget.startupHeartbeat ?? _markStartedOk)());
    });
  }

  void _retryStartup() {
    if (!_startupStorageFailed) return;
    setState(() => _startupStorageFailed = false);
    unawaited(_load());
  }

  /// The window going away is the last chance to send what is queued. It is not
  /// a lock any more: the program used to close the database and put the PIN
  /// gate back here, which is what made it ask again every time he switched to
  /// another program. One sign-in per run is the rule now, and the moon button
  /// is the lock.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.hidden:
      case AppLifecycleState.paused:
      case AppLifecycleState.detached:
        unawaited(_app.pushQueued());
      case AppLifecycleState.resumed:
        unawaited(_app.checkForUpdates());
      case AppLifecycleState.inactive:
        break;
    }
  }

  @override
  void dispose() {
    _updateTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// After an update the updater waits for this file before it trusts the new
  /// build. No file inside its window means the window never came up, and it
  /// puts the previous version back (docs/desktop-updates.md). Written once,
  /// on the first frame that shows a screen, and never allowed to take the app
  /// down if the write fails.
  Future<void> _markStartedOk() async {
    if (!Platform.isWindows) return;
    try {
      // The updater waits for this file, and it looks for it at exactly this
      // path (docs/windows-build.md): %LOCALAPPDATA%\G-Empire\ERP\started.txt.
      // Neither side may work it out from the exe's folder - an installed
      // program lives in ...\Programs\G-Empire ERP, so "one folder up" is
      // somewhere the app never writes, and a good build would be rolled back
      // for missing its own heartbeat.
      final dir = await erpStateDirectory();
      await File('${dir.path}${Platform.pathSeparator}started.txt').writeAsString(
        '${const String.fromEnvironment('GEMPIRE_VERSION', defaultValue: 'dev')} '
        '${DateTime.now().toUtc().toIso8601String()}',
        flush: true,
      );
    } catch (e) {
      debugPrint('startup heartbeat not written: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    // No pointer or key listener wraps the app any more: they existed to restart
    // the idle clock, and there is no idle clock to restart.
    //
    // The language choice drives the whole app, not only the workspace: Flutter
    // supplies its own words too (a date picker's months, the text selection
    // menu, a tooltip's "Show menu"), and an English screen with an Arabic
    // picker in it is the same complaint in a smaller place. The AnimatedBuilder
    // is what keeps that live: the Appearance menu's toggle notifies
    // DisplayPrefs, this rebuilds, and Material's own strings change with the
    // workspace's instead of waiting for a restart.
    return AnimatedBuilder(
      animation: DisplayPrefs.instance,
      builder: (context, _) {
        final arabic = DisplayPrefs.instance.arabic;
        return _appShell(context, arabic ? const Locale('ar') : const Locale('en'));
      },
    );
  }

  Widget _appShell(BuildContext context, Locale locale) {
    return MaterialApp(
      title: 'G-EMPIRE ERP',
      debugShowCheckedModeBanner: false,
      // One type system with the web and the phone: Proxima Nova for Latin,
      // Cairo for Arabic (both shipped in assets/fonts and declared in
      // pubspec.yaml). The desktop used to pass no font at all, so it drew
      // Roboto -- a face neither of the other two surfaces has.
      theme: ErpTheme.build(
        fontFamily: 'Proxima Nova',
        fontFamilyFallback: const ['Cairo'],
      ),
      locale: locale,
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: !_loaded
          ? _startupStorageFailed
              ? FileBlockedFrame(
                  title: En.tr(Ar.fileBlockedTitle, En.fileBlockedTitle),
                  children: [
                    const SizedBox(height: 14),
                    Text(En.tr(Ar.startupStorageBody, En.startupStorageBody),
                        style: TextStyle(color: ErpTheme.text, fontSize: 13.5, height: 1.6)),
                    const SizedBox(height: 16),
                    Text(En.tr(Ar.startupStorageAdvice, En.startupStorageAdvice),
                        style: TextStyle(color: ErpTheme.dim, fontSize: 12.5, height: 1.6)),
                    const SizedBox(height: 18),
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: ElevatedButton(
                        key: const ValueKey('startup-storage-retry'),
                        onPressed: _retryStartup,
                        child: Text(En.tr(Ar.startupStorageRetry, En.startupStorageRetry)),
                      ),
                    ),
                  ],
                )
              : const Scaffold(body: Center(child: CircularProgressIndicator()))
          : AnimatedBuilder(
              animation: _app,
              builder: (context, _) {
                final Widget screen;
                if (!_app.signedIn) {
                  screen = SignInScreen(app: _app);
                } else if (_app.signingIn) {
                  // The session expired under a file that is still open. The
                  // sign-in screen sits over it, and "back" returns to the page
                  // he was on: the file, and the queue in it, never closed.
                  screen = SignInScreen(app: _app, onBack: _app.cancelSignIn);
                } else if (_app.locked) {
                  // "Update the program" on a file this build cannot open is a
                  // real action now: it asks the channel, and the strip above
                  // says what it found.
                  final skipped = _app.rolledBackUpdate?.manifest;
                  screen = PinGateScreen(
                    app: _app,
                    onUpdateProgram: () => showUpdateScreen(context, _app),
                    onInstallAnyway: skipped == null ? null : () => showUpdateScreen(context, _app),
                  );
                } else {
                  // The program opens on Home, the first row of the rail, as the web does.
                  // The class default stays /production-board: three tests build
                  // the workspace with no route to exercise the board's mount.
                  screen = DesktopWorkspace(
                    key: ValueKey(_app.account?['user_id']),
                    app: _app,
                    initialRoute: '/',
                  );
                }
                // The strip sits above whichever screen is showing, so an
                // update is never a dialog over half-typed work.
                return Column(
                  children: [
                    UpdateBanner(app: _app),
                    Expanded(child: screen),
                  ],
                );
              },
            ),
    );
  }
}
