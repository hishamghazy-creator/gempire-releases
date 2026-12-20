/// English frames of the real workspace, for looking at rather than inferring.
///
/// Not goldens: nothing here compares against a committed image. Run it with
/// GEMPIRE_ENGLISH_FRAMES set to a directory and it writes 1440x900 PNGs of the
/// shell as it now opens - English, with the rail and the top bar.
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gempire_desktop/src/app_state.dart';
import 'package:gempire_desktop/src/page_api.dart';
import 'package:gempire_desktop/src/secure_store.dart';
import 'package:gempire_desktop/src/settings/display_prefs.dart';
import 'package:gempire_desktop/src/shell/desktop_workspace.dart';
import 'package:gempire_sync/gempire_sync.dart';

import 'nav_manifest_test.dart' show payload;

const frame = ValueKey('english-frame');

class _MemStore implements KeyValueStore {
  final Map<String, String> map = {};
  @override
  Future<String?> read(String key) async => map[key];
  @override
  Future<void> write(String key, String value) async => map[key] = value;
  @override
  Future<void> delete(String key) async => map.remove(key);
}

Future<void> _save(WidgetTester tester, String name) async {
  final dir = Platform.environment['GEMPIRE_ENGLISH_FRAMES'];
  if (dir == null) return;
  await tester.runAsync(() async {
    final boundary = tester.renderObject<RenderRepaintBoundary>(find.byKey(frame));
    final image = await boundary.toImage();
    final encoded = (await image.toByteData(format: ui.ImageByteFormat.png))!;
    image.dispose();
    Directory(dir).createSync(recursive: true);
    File('$dir/$name.png').writeAsBytesSync(encoded.buffer.asUint8List());
  });
}

void main() {
  setUpAll(() async {
    await (FontLoader('Cairo')..addFont(rootBundle.load('assets/fonts/cairo-variable.ttf'))).load();
  });

  Future<void> show(WidgetTester tester, String route) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    // English is the default, so a fresh DisplayPrefs is exactly what the
    // program opens with. Loaded before the workspace is built, as main() does.
    final prefs = DisplayPrefs(store: _MemStore());
    await prefs.load();
    expect(prefs.arabic, isFalse);

    final app = AppState()..seed(userName: 'HISHAM GHAZY', online: true, lastSync: DateTime(2026, 12, 20, 1, 40));
    app.navRail = NavRail.tryFromCurrentJson(payload('owner'))!;
    app.pageApi = PageApi.fake(const ApiResult.offline());
    addTearDown(app.dispose);

    await tester.pumpWidget(
      RepaintBoundary(
        key: frame,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          locale: const Locale('en'),
          supportedLocales: const [Locale('en')],
          home: Scaffold(
            body: AnimatedBuilder(
              animation: app,
              builder: (_, _) => DesktopWorkspace(app: app, initialRoute: route, prefs: prefs),
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 80));
  }

  testWidgets('the shell on the work station', (tester) async {
    await show(tester, '/production-board');
    await _save(tester, '01-work-station');
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the Home page', (tester) async {
    await show(tester, '/');
    await _save(tester, '02-home');
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Settings, the sleep card', (tester) async {
    await show(tester, '/settings');
    await _save(tester, '03-settings');
    await tester.pumpWidget(const SizedBox());
  });
}
