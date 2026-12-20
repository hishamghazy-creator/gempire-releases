/// The strip that offers an update, rendered rather than described.
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gempire_desktop/src/app_state.dart';
import 'package:gempire_desktop/src/strings.dart';
import 'package:gempire_desktop/src/settings/display_prefs.dart';
import 'package:gempire_desktop/src/theme.dart';
import 'package:gempire_desktop/src/updater.dart';
import 'package:gempire_desktop/src/widgets/update_banner.dart';

Future<void> loadFonts() async {
  Future<void> load(String family, String path) async {
    final file = File(path);
    if (!file.existsSync()) return;
    final bytes = file.readAsBytesSync();
    final loader = FontLoader(family)..addFont(Future.value(ByteData.view(bytes.buffer)));
    await loader.load();
  }

  // The same fonts the other renders use, so this strip is compared to the
  // screens around it and not to a fallback face.
  await load('Roboto',
      '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts/Roboto-Regular.ttf');
  await load('NotoKufiArabic', '/usr/share/fonts/truetype/noto/NotoKufiArabic-Regular.ttf');
  await load('MaterialIcons',
      '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
}

Widget shell(Widget child) => MaterialApp(
      theme: ErpTheme.build(fontFamily: 'Roboto', fontFamilyFallback: const ['NotoKufiArabic']),
      locale: const Locale('ar'),
      home: Scaffold(body: child),
    );

UpdateDecision decisionFor(UpdateVerdict verdict) => UpdateDecision(
      verdict,
      manifest: const UpdateManifest(
        channel: 'windows-desktop',
        version: '1.3.138',
        build: 1,
        display: '1.3.138 (1)',
        file: 'gempire-desktop.zip',
        url: 'https://example.invalid/package.zip',
        sha256: 'abc',
        size: 10,
        minSupported: '1.0.0',
        revoked: [],
      ),
    );

void main() {
  setUp(() => uiLanguage = () => true);
  tearDown(() => uiLanguage = () => DisplayPrefs.instance.arabic);

  setUpAll(loadFonts);

  testWidgets('a newer version is offered with a way to say later', (tester) async {
    tester.view.physicalSize = const Size(1280, 720);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final app = AppState();
    addTearDown(app.dispose);
    app.update = decisionFor(UpdateVerdict.available);

    await tester.pumpWidget(shell(Column(children: [UpdateBanner(app: app), const Expanded(child: SizedBox())])));
    await tester.pumpAndSettle();

    expect(find.text(Ar.updateReadyTitle), findsOneWidget);
    expect(find.textContaining('1.3.138 (1)'), findsOneWidget);
    expect(find.text(Ar.updateDetails), findsOneWidget);
    expect(find.text(Ar.updateLater), findsOneWidget, reason: 'an available update is a choice');

    await expectLater(find.byType(UpdateBanner), matchesGoldenFile('goldens/update_banner.png'));
  });

  testWidgets('a version that must not run has no "later"', (tester) async {
    tester.view.physicalSize = const Size(1280, 720);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final app = AppState();
    addTearDown(app.dispose);
    app.update = decisionFor(UpdateVerdict.mustUpdate);

    await tester.pumpWidget(shell(Column(children: [UpdateBanner(app: app), const Expanded(child: SizedBox())])));
    await tester.pumpAndSettle();

    expect(find.text(Ar.updateMustTitle), findsOneWidget);
    expect(find.text(Ar.updateLater), findsNothing);
    expect(find.text(Ar.updateDetails), findsOneWidget);

    await expectLater(find.byType(UpdateBanner), matchesGoldenFile('goldens/update_banner_required.png'));
  });

  testWidgets('nothing is shown when there is nothing to say', (tester) async {
    final app = AppState();
    addTearDown(app.dispose);
    await tester.pumpWidget(shell(Column(children: [UpdateBanner(app: app), const Expanded(child: SizedBox())])));
    expect(find.byType(Material), findsWidgets);
    expect(find.text(Ar.updateReadyTitle), findsNothing);
  });
}
