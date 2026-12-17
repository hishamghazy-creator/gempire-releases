import 'dart:ffi';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:sqlite3/open.dart';

import 'src/app_state.dart';
import 'src/screens/attendance.dart';
import 'src/screens/board.dart';
import 'src/screens/notifications.dart';
import 'src/screens/pin_gate.dart';
import 'src/screens/sign_in.dart';
import 'src/screens/work_station.dart';
import 'src/theme.dart';

/// The engine talks to SQLite through `package:sqlite3`, which loads the
/// library by name from the system. On Windows the database library ships
/// inside the app (the SQLCipher build), next to the exe, so it has to be
/// opened from there. Without this the app throws the first time it opens the
/// local copy, which is the first thing it does.
void _openLocalDatabaseLibrary() {
  if (!Platform.isWindows) return;
  open.overrideFor(OperatingSystem.windows, () {
    for (final name in const ['sqlcipher.dll', 'sqlite3.dll']) {
      try {
        return DynamicLibrary.open(name);
      } on ArgumentError {
        continue;
      }
    }
    throw StateError('no SQLCipher library next to the app: expected sqlcipher.dll');
  });
}

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  _openLocalDatabaseLibrary();
  runApp(const GempireDesktopApp());
}

class GempireDesktopApp extends StatefulWidget {
  const GempireDesktopApp({super.key, this.app});
  final AppState? app;

  @override
  State<GempireDesktopApp> createState() => _GempireDesktopAppState();
}

class _GempireDesktopAppState extends State<GempireDesktopApp> {
  late final AppState _app = widget.app ?? AppState();
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _app.load().then((_) {
      if (mounted) setState(() => _loaded = true);
    });
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'G-EMPIRE ERP',
      debugShowCheckedModeBanner: false,
      theme: ErpTheme.build(),
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: !_loaded
          ? const Scaffold(body: Center(child: CircularProgressIndicator()))
          : AnimatedBuilder(
              animation: _app,
              builder: (context, _) {
                if (!_app.signedIn) return SignInScreen(app: _app);
                if (_app.locked) return PinGateScreen(app: _app);
                if (_app.attendanceView) return AttendanceScreen(app: _app);
                if (_app.notificationsView) return NotificationsScreen(app: _app);
                return _app.boardView ? BoardScreen(app: _app) : WorkStationScreen(app: _app);
              },
            ),
    );
  }
}
