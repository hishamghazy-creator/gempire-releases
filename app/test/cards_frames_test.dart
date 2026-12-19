// Plain pictures of the cards this round built, for a person to look at.
//
// These are frames, not goldens: they are written with --update-goldens into
// test/frames/ and are not part of the repository's golden set. Regenerate with
//   flutter test --update-goldens test/cards_frames_test.dart
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gempire_desktop/src/app_state.dart';
import 'package:gempire_desktop/src/design/desktop_theme.dart';
import 'package:gempire_desktop/src/screens/attendance.dart';
import 'package:gempire_desktop/src/screens/clients/client_page.dart';
import 'package:gempire_desktop/src/screens/hr/departments_page.dart';
import 'package:gempire_desktop/src/screens/hr/employees_page.dart';
import 'package:gempire_desktop/src/screens/hr/my_card_page.dart';

import 'hr_cards_test.dart' as hr;
import 'client_work_cards_test.dart' as cl;

const _frameKey = ValueKey('frame');

Widget _app(Widget body) => MaterialApp(
  debugShowCheckedModeBanner: false,
  locale: const Locale('ar'),
  supportedLocales: const [Locale('ar'), Locale('en')],
  localizationsDelegates: GlobalMaterialLocalizations.delegates,
  theme: DesktopTheme.dark(arabic: true),
  home: Scaffold(
    body: RepaintBoundary(key: _frameKey, child: body),
  ),
);

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 14; i++) {
    await tester.pump(const Duration(milliseconds: 40));
  }
}

Future<void> _frame(
  WidgetTester tester,
  Widget page,
  String name, {
  Size size = const Size(1440, 1600),
  String? open,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(_app(page));
  await _settle(tester);
  if (open != null) {
    await tester.tap(find.text(open).first);
    await _settle(tester);
  }
  expect(tester.takeException(), isNull);
  await expectLater(
    find.byKey(_frameKey),
    matchesGoldenFile('frames/$name.png'),
  );
}

void main() {
  setUpAll(() async {
    final cairo = FontLoader('Cairo')
      ..addFont(rootBundle.load('assets/fonts/cairo-variable.ttf'));
    await cairo.load();
    final icons = FontLoader('MaterialIcons')
      ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
    await icons.load();
    final segoe = FontLoader('Segoe UI')
      ..addFont(rootBundle.load('assets/fonts/cairo-variable.ttf'));
    await segoe.load();
  });

  testWidgets('client page, the three cards', (tester) async {
    await _frame(
      tester,
      ClientPage(api: cl.frameApi(), clientId: 38),
      'client_three_cards',
      size: const Size(1440, 2300),
    );
  });

  testWidgets('employees, the new-employee panel open', (tester) async {
    await _frame(
      tester,
      EmployeesPage(api: hr.frameApi()),
      'employees_new_panel',
      size: const Size(1440, 2000),
      open: '+ إضافة موظف',
    );
  });

  testWidgets('my card, the four cards', (tester) async {
    await _frame(
      tester,
      MyCardPage(api: hr.frameApi()),
      'my_card_four_cards',
      size: const Size(1440, 2100),
      open: 'طلب إذن',
    );
  });

  testWidgets('departments, editable', (tester) async {
    await _frame(
      tester,
      DepartmentsPage(api: hr.frameApi()),
      'departments_editable',
      size: const Size(1440, 1700),
      open: '+ إضافة قسم',
    );
  });

  testWidgets('attendance, manual entry and settings', (tester) async {
    final app = AppState();
    addTearDown(app.dispose);
    await _frame(
      tester,
      AttendanceScreen(app: app, api: hr.frameApi()),
      'attendance_manual_settings',
      size: const Size(1440, 2800),
    );
  });
}
