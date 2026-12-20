/// The language the desktop opens in, and that it remembers it.
///
/// He asked for the program to open in English every time. The flag used to be
/// a hardcoded `true` in the workspace and the only writer was the Appearance
/// menu, which stored nothing: a restart threw the choice away and came back in
/// Arabic. The choice now lives in DisplayPrefs with English as its default.
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gempire_desktop/src/app_state.dart';
import 'package:gempire_desktop/src/page_api.dart';
import 'package:gempire_desktop/src/secure_store.dart';
import 'package:gempire_desktop/src/settings/display_prefs.dart';
import 'package:gempire_desktop/src/shell/desktop_workspace.dart';
import 'package:gempire_sync/gempire_sync.dart';

import 'nav_manifest_test.dart' show payload;

class _MemoryStore implements KeyValueStore {
  final Map<String, String> map = {};
  @override
  Future<String?> read(String key) async => map[key];
  @override
  Future<void> write(String key, String value) async => map[key] = value;
  @override
  Future<void> delete(String key) async => map.remove(key);
}

void main() {
  testWidgets('diag ar', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final store = _MemoryStore();
    print('A');
    await DisplayPrefs(store: store).saveArabic(true);
    print('B');
    final prefs = DisplayPrefs(store: store);
    await prefs.load();
    print('C ${prefs.arabic}');
    final app = AppState()..seed(userName: 'Fixture');
    app.navRail = NavRail.tryFromCurrentJson(payload('owner'))!;
    app.pageApi = PageApi.fake(const ApiResult.offline());
    addTearDown(app.dispose);
    print('D');
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AnimatedBuilder(
            animation: app,
            builder: (_, _) => DesktopWorkspace(app: app, prefs: prefs),
          ),
        ),
      ),
    );
    print('E');
    await tester.pump(const Duration(milliseconds: 50));
    print('F');
    expect(find.text('غير متصل'), findsOneWidget);
    print('G');
    await tester.pumpWidget(const SizedBox());
    print('H');
  });
}
