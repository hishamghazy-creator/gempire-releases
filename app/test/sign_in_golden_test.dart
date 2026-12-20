/// The first screen anybody sees: signing in once, in Arabic, right to left.
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gempire_desktop/src/app_state.dart';
import 'package:gempire_desktop/src/screens/sign_in.dart';
import 'package:gempire_desktop/src/settings/display_prefs.dart';
import 'package:gempire_desktop/src/theme.dart';

Future<void> _loadFont(String family, String path) async {
  final bytes = File(path).readAsBytesSync();
  final loader = FontLoader(family)..addFont(Future.value(ByteData.view(bytes.buffer)));
  await loader.load();
}

/// The shell the app itself uses: Arabic locale, so the picture is laid out
/// right-to-left exactly as the desktop build lays it out. A golden taken in
/// an English shell is a picture of a screen nobody will ever see.
Widget _shell(Widget home) => MaterialApp(
      debugShowCheckedModeBanner: false,
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: ErpTheme.build(fontFamily: 'Roboto', fontFamilyFallback: const ['NotoKufiArabic']),
      home: home,
    );

void main() {
  setUp(() {
    // This frame was cut in Arabic; the program's default is English now, so a
    // golden test states the language it draws.
    uiLanguage = () => true;
  });
  tearDown(() => uiLanguage = () => DisplayPrefs.instance.arabic);

  setUpAll(() async {
    await _loadFont('Roboto', '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts/Roboto-Regular.ttf');
    await _loadFont('NotoKufiArabic', '/usr/share/fonts/truetype/noto/NotoKufiArabic-Regular.ttf');
    await _loadFont('MaterialIcons',
        '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
  });

  testWidgets('sign in, Arabic and right to left', (tester) async {
    tester.view.physicalSize = const Size(1280, 720);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final app = AppState();
    addTearDown(app.dispose);

    await tester.pumpWidget(_shell(SignInScreen(app: app)));
    await tester.pumpAndSettle();

    // Every label on the card is Arabic; nothing here is the server's English.
    expect(find.text('تسجيل الدخول'), findsOneWidget);
    expect(find.text('البريد الإلكتروني'), findsOneWidget);
    expect(find.text('كلمة المرور'), findsOneWidget);
    expect(find.text('عنوان السيرفر'), findsOneWidget);

    await expectLater(find.byType(SignInScreen), matchesGoldenFile('goldens/sign_in.png'));
  });
}
