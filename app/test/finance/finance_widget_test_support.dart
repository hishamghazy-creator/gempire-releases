// Keep Material aligned with the application dependency.
// ignore_for_file: deprecated_member_use

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gempire_desktop/src/design/desktop_theme.dart';

Widget financeTestApp(Widget body, GlobalKey key) => RepaintBoundary(
  key: key,
  child: MaterialApp(
    debugShowCheckedModeBanner: false,
    locale: const Locale('ar'),
    supportedLocales: const [Locale('ar'), Locale('en')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    theme: DesktopTheme.dark(arabic: true),
    home: Scaffold(body: body),
  ),
);

Future<void> captureFinanceFixture(
  WidgetTester tester,
  GlobalKey key,
  String env,
) async {
  final path = Platform.environment[env];
  if (path == null) return;
  final boundary =
      key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  await tester.runAsync(() async {
    final image = await boundary.toImage();
    final bytes = (await image.toByteData(format: ui.ImageByteFormat.png))!;
    await File(path).writeAsBytes(bytes.buffer.asUint8List());
    image.dispose();
  });
}

Future<void> loadFinanceFixtureFont() async {
  final cairo = FontLoader('Cairo')
    ..addFont(rootBundle.load('assets/fonts/cairo-variable.ttf'));
  await cairo.load();
}
