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
  setUp(() async {
    // The workspace reads the one shared instance, as the program does. Each
    // test starts from the default rather than from the last test's choice.
    await DisplayPrefs.instance.saveArabic(false);
  });

  test('English is the default, and the choice is kept on this PC', () async {
    final store = _MemoryStore();
    final fresh = DisplayPrefs(store: store);
    await fresh.load();
    expect(fresh.arabic, isFalse, reason: 'a fresh install opens in English');

    expect(await fresh.saveArabic(true), isTrue);
    expect(fresh.arabic, isTrue);
    expect(store.map['settings.display.arabic'], '1');

    // The next start reads it back.
    final next = DisplayPrefs(store: store);
    await next.load();
    expect(next.arabic, isTrue, reason: 'the choice survives a restart');

    expect(await next.saveArabic(false), isTrue);
    expect(store.map['settings.display.arabic'], '0');
  });

  test('a store that will not keep it still applies it for this session', () async {
    final prefs = DisplayPrefs(store: _RefusingStore());
    await prefs.load();
    expect(prefs.arabic, isFalse);
    expect(await prefs.saveArabic(true), isFalse, reason: 'the device said no');
    expect(prefs.arabic, isTrue, reason: 'the choice is in force until the program ends');
  });

  testWidgets('the workspace opens in English, and the Appearance menu keeps Arabic', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final app = AppState()..seed(userName: 'Fixture');
    app.navRail = NavRail.tryFromCurrentJson(payload('owner'))!;
    app.pageApi = PageApi.fake(const ApiResult.offline());
    addTearDown(app.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AnimatedBuilder(
            animation: app,
            builder: (_, _) => DesktopWorkspace(app: app),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 50));

    // The top bar's connection line is the cheapest honest witness of which
    // language the shell is drawing in.
    expect(find.text('Offline'), findsOneWidget);
    expect(find.text('غير متصل'), findsNothing);

    // The Appearance menu offers the other language, and taking it is kept.
    await tester.tap(find.byKey(const ValueKey('shell-top-appearance')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('العربية'));
    await tester.pumpAndSettle();

    expect(DisplayPrefs.instance.arabic, isTrue);
    expect(find.text('غير متصل'), findsOneWidget);
    expect(find.text('Offline'), findsNothing);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a workspace built after that choice opens in Arabic', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    // The choice as the Appearance menu leaves it, and a fresh read of it: what
    // the next start of the program does, because main() loads the preferences
    // before the workspace is created.
    final store = _MemoryStore();
    await DisplayPrefs(store: store).saveArabic(true);
    final prefs = DisplayPrefs(store: store);
    await prefs.load();
    expect(prefs.arabic, isTrue);

    final app = AppState()..seed(userName: 'Fixture');
    app.navRail = NavRail.tryFromCurrentJson(payload('owner'))!;
    app.pageApi = PageApi.fake(const ApiResult.offline());
    addTearDown(app.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AnimatedBuilder(
            animation: app,
            builder: (_, _) => DesktopWorkspace(key: const ValueKey('second-run'), app: app, prefs: prefs),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.text('غير متصل'), findsOneWidget);
    expect(find.text('Offline'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });
}

/// A key store that takes writes and keeps none of them: the case the settings
/// page already knows about ("applied for this session, not saved").
class _RefusingStore implements KeyValueStore {
  @override
  Future<String?> read(String key) async => null;
  @override
  Future<void> write(String key, String value) async => throw StateError('refused');
  @override
  Future<void> delete(String key) async => throw StateError('refused');
}
