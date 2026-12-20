// What every registered screen says with the internet off.
//
// This is the proof harness for the offline round: it opens each route in
// kScreenRoutes with a PageApi that never reaches the network, at the window
// the office PC actually uses (1440x900), and does two things with what it
// finds:
//
//   * prints every string the screen drew, route by route, so the wording can
//     be read without a screenshot; and
//   * writes a frame into test/frames/offline/ for the screens that changed.
//
// Plain PNGs, not goldens: run
//   flutter test test/offline_frames.dart --update-goldens
// and nothing asserts against them. The file is deliberately not named
// `*_test.dart`, so the gate does not run it.
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gempire_desktop/src/app_state.dart';
import 'package:gempire_desktop/src/page_api.dart';
import 'package:gempire_desktop/src/screens/offline/offline_copy.dart';
import 'package:gempire_desktop/src/shell/desktop_workspace.dart';
import 'package:gempire_sync/gempire_sync.dart';

import 'nav_manifest_test.dart' show payload;
import 'page_registration_test.dart' show pageRoutes;

/// The four sentences this round exists to remove, and the honest ones that
/// replace them. A frame that still carries one of these is a page that lied.
const lies = <String>[
  'السيرفر ما رجّعش أي مشروع في نطاقك',
  'The server returned no projects in your scope',
  'مفيش موظفين مطابقين',
  'No matching people',
  'مفيش أقسام',
  'No departments',
  'مش قادرين نحمّل اللوحة',
  "Couldn't load the board",
];

/// The pages this round touched, in the order the report lists them. Their
/// frames are written; the rest are printed only.
const changedRoutes = <String>[
  '/',
  '/production-board',
  '/clients',
  '/projects',
  '/employees',
  '/organization/departments',
  '/my-card',
  '/human-resources',
  '/notifications',
  '/communications/notifications',
  '/attendance',
];

String _slug(String route) => route == '/'
    ? 'home'
    : route.replaceAll('/', '_').replaceAll(RegExp('^_'), '');

/// Every string on screen, in draw order, without duplicates.
List<String> _drawn(WidgetTester tester) {
  final seen = <String>{};
  for (final element in find.byType(Text).evaluate()) {
    final data = (element.widget as Text).data;
    if (data == null) continue;
    final line = data.trim();
    if (line.isEmpty) continue;
    seen.add(line);
  }
  return seen.toList();
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 16; i++) {
    await tester.pump(const Duration(milliseconds: 40));
  }
}

Future<List<String>> _pumpRoute(
  WidgetTester tester,
  String route, {
  required bool arabic,
  required String frameName,
}) async {
  tester.view.physicalSize = const Size(1440, 900);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  final app = AppState()
    ..seed(
      userName: 'HISHAM GHAZY',
      // No line, and the copy on this PC was last synced two days ago: the
      // frame has to be able to say how stale it is.
      online: false,
      lastSync: DateTime(2026, 12, 18, 22, 40),
    );
  app.navRail = NavRail.tryFromCurrentJson(payload('owner'))!;
  app.pageApi = PageApi.fake(const ApiResult.offline());

  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        body: RepaintBoundary(
          key: const ValueKey('frame'),
          child: DesktopWorkspace(
            app: app,
            initialRoute: route,
            initialArabic: arabic,
          ),
        ),
      ),
    ),
  );
  await _settle(tester);
  final drawn = _drawn(tester);
  expect(tester.takeException(), isNull, reason: '$route threw while drawing');
  if (frameName.isNotEmpty) {
    await expectLater(
      find.byKey(const ValueKey('frame')),
      matchesGoldenFile('frames/offline/$frameName.png'),
    );
  }
  app.dispose();
  await tester.pumpWidget(const SizedBox());
  await tester.pump();
  return drawn;
}

void main() {
  setUpAll(() async {
    final cairo = FontLoader('Cairo')
      ..addFont(rootBundle.load('assets/fonts/cairo-variable.ttf'));
    await cairo.load();
    final icons = FontLoader('MaterialIcons')
      ..addFont(
        rootBundle.load(
          '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/'
          'material_fonts/MaterialIcons-Regular.otf',
        ),
      );
    await icons.load();
  });

  testWidgets('what each route says with no connection', (tester) async {
    final report = <String, List<String>>{};
    final offenders = <String, List<String>>{};
    // pageRoutes lists the pages with a rail row; the board is registered but
    // carried in that file's gap list, so it is named here.
    for (final route in [...pageRoutes.keys, '/production-board']) {
      final frame = changedRoutes.contains(route) ? _slug(route) : '';
      final drawn = await _pumpRoute(
        tester,
        route,
        arabic: true,
        frameName: frame,
      );
      report[route] = drawn;
      final hit = drawn.where((line) => lies.contains(line)).toList();
      if (hit.isNotEmpty) offenders[route] = hit;
    }

    // One block per route: the report in the terminal, in the same order the
    // rail draws them.
    final buffer = StringBuffer();
    for (final entry in report.entries) {
      buffer.writeln('--- ${entry.key}  [${offlineClassOf(entry.key).name}]');
      for (final line in entry.value) {
        buffer.writeln('    $line');
      }
    }
    // ignore: avoid_print
    print(buffer.toString());
    // ignore: avoid_print
    print('OFFENDERS: $offenders');
    expect(
      offenders,
      isEmpty,
      reason: 'these screens still say the server answered when it was never '
          'asked: $offenders',
    );
  });

  testWidgets('the same screens in English', (tester) async {
    final buffer = StringBuffer();
    for (final route in changedRoutes) {
      final drawn = await _pumpRoute(
        tester,
        route,
        arabic: false,
        frameName: '${_slug(route)}_en',
      );
      buffer.writeln('--- $route (en)');
      for (final line in drawn) {
        buffer.writeln('    $line');
      }
    }
    // ignore: avoid_print
    print(buffer.toString());
  });
}
