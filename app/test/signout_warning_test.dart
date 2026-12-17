/// Signing out with unsent work: the person is told what is queued and that it
/// stays, and a plain "sign out" cannot happen silently.
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gempire_desktop/src/app_state.dart';
import 'package:gempire_desktop/src/strings.dart';
import 'package:gempire_desktop/src/screens/work_station.dart';
import 'package:gempire_desktop/src/theme.dart';

Future<void> _loadFont(String family, String path) async {
  final bytes = File(path).readAsBytesSync();
  final loader = FontLoader(family)..addFont(Future.value(ByteData.view(bytes.buffer)));
  await loader.load();
}

void main() {
  setUpAll(() async {
    await _loadFont('Roboto', '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts/Roboto-Regular.ttf');
    await _loadFont('NotoKufiArabic', '/usr/share/fonts/truetype/noto/NotoKufiArabic-Regular.ttf');
    await _loadFont('MaterialIcons',
        '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
  });

  testWidgets('signing out with a queue asks first and says what is kept', (tester) async {
    tester.view.physicalSize = const Size(1180, 760);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final app = AppState();
    app.seed(userName: 'Nour', online: false, queued: 2, lastSync: DateTime(2026, 12, 17, 9, 42));
    addTearDown(app.dispose);

    await tester.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ErpTheme.build(fontFamily: 'Roboto', fontFamilyFallback: const ['NotoKufiArabic']),
      home: Directionality(textDirection: TextDirection.rtl, child: WorkStationScreen(app: app)),
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.byType(PopupMenuButton<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text(Ar.signOut).last);
    await tester.pumpAndSettle();

    expect(find.text(Ar.signOutTitle), findsOneWidget);
    expect(find.textContaining(Ar.signOutWithQueue), findsOneWidget);
    expect(find.textContaining('2'), findsWidgets);
    expect(find.text(Ar.signOutAnyway), findsOneWidget);
  });

  // The field bug: with nothing queued the menu signed straight out, so one tap
  // on a three-dot button ended the session. A menu must never do that.
  testWidgets('signing out with nothing queued still asks first', (tester) async {
    tester.view.physicalSize = const Size(1180, 760);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final app = AppState();
    app.seed(userName: 'Nour', online: true, queued: 0, lastSync: DateTime(2026, 12, 17, 9, 42));
    addTearDown(app.dispose);

    await tester.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ErpTheme.build(fontFamily: 'Roboto', fontFamilyFallback: const ['NotoKufiArabic']),
      home: Directionality(textDirection: TextDirection.rtl, child: WorkStationScreen(app: app)),
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.byType(PopupMenuButton<String>));
    await tester.pumpAndSettle();
    expect(find.text(Ar.accountMenu), findsNothing); // the label is a tooltip, not a row
    await tester.tap(find.text(Ar.signOut).last);
    await tester.pumpAndSettle();

    expect(find.text(Ar.signOutTitle), findsOneWidget);
    expect(find.text(Ar.signOutNoQueue), findsOneWidget);
    // Nothing is ended until the person says so: the question is still up and
    // the machine has not been sent back to the PIN screen.
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(find.text(Ar.stay), findsOneWidget);

    await tester.tap(find.text(Ar.stay));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
  });
}
