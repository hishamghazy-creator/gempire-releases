/// The door into the project pages: which routes open, which stay out of the
/// rail, and which are refused.
///
/// The web gives `/projects` a rail row ("مشاريعي") and gives `/projects/{id}`
/// none: one project is reached from the list, the rail keeps the list
/// selected, and the back arrow returns to it. This test holds both halves -
/// the list opens from the rail and the project opens when asked - and it
/// holds the gate shut on everything else: a record route with a non-numeric
/// id, and a rail route this build has no screen for.
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gempire_desktop/src/app_state.dart';
import 'package:gempire_desktop/src/page_api.dart';
import 'package:gempire_desktop/src/screens/projects/project_page.dart';
import 'package:gempire_desktop/src/screens/projects/projects_list_page.dart';
import 'package:gempire_desktop/src/shell/desktop_shell.dart';
import 'package:gempire_desktop/src/shell/desktop_workspace.dart';
import 'package:gempire_desktop/src/shell/nav_presentation.dart';
import 'package:gempire_sync/gempire_sync.dart';

import 'nav_manifest_test.dart' show payload;

Future<AppState> _app(WidgetTester tester, String route) async {
  tester.view.physicalSize = const Size(1440, 900);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  final app = AppState()..seed(userName: 'Fixture');
  app.navRail = NavRail.tryFromCurrentJson(payload('owner'))!;
  app.pageApi = PageApi.fake(const ApiResult.ok(null));
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: AnimatedBuilder(
          animation: app,
          builder: (_, _) => DesktopWorkspace(app: app, initialRoute: route),
        ),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 50));
  return app;
}

void main() {
  test('a record route is one list and one numeric id, or nothing', () {
    expect(recordRouteOf('/projects/25'), (list: '/projects', id: 25));
    expect(recordRouteOf('/clients/19'), (list: '/clients', id: 19));
    // Not a record: no id, a word instead of an id, a zero, a deeper path, and
    // a list that has no record page at all.
    expect(recordRouteOf('/projects'), isNull);
    expect(recordRouteOf('/projects/'), isNull);
    expect(recordRouteOf('/projects/abc'), isNull);
    expect(recordRouteOf('/projects/0'), isNull);
    expect(recordRouteOf('/projects/25/monthly-plans'), isNull);
    expect(recordRouteOf('/finance/invoices/9'), isNull);
    expect(recordRouteOf('/employee-logins/3'), isNull);
  });

  test('the list has a rail row; the project page does not', () {
    expect(kScreenRoutes, contains('/projects'));
    expect(kScreenRoutes, isNot(contains('/projects/25')));
  });

  testWidgets('/projects opens the list and appears in the rail', (
    tester,
  ) async {
    final app = await _app(tester, '/projects');
    expect(find.byType(ProjectsListPage), findsOneWidget);
    expect(find.byType(ContentUnavailable), findsNothing);

    final drawn = tester.widget<DesktopShell>(find.byType(DesktopShell)).manifest!;
    expect(
      drawn.links.map((row) => row.route),
      contains('/projects'),
      reason: 'the list is a rail row on the web, so it is one here',
    );
    app.dispose();
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('/projects/25 opens the project page but stays out of the rail', (
    tester,
  ) async {
    final app = await _app(tester, '/projects/25');
    expect(find.byType(ProjectPage), findsOneWidget);
    expect(find.byType(ContentUnavailable), findsNothing);

    final drawn = tester.widget<DesktopShell>(find.byType(DesktopShell)).manifest!;
    expect(
      drawn.links.map((row) => row.route),
      isNot(contains('/projects/25')),
      reason: 'the web has no rail row for one project',
    );
    app.dispose();
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a record route without a number cannot open a page', (
    tester,
  ) async {
    final app = await _app(tester, '/projects/abc');
    expect(find.byType(ProjectPage), findsNothing);
    expect(find.byType(ContentUnavailable), findsOneWidget);
    app.dispose();
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a rail route with no screen still cannot open', (tester) async {
    final app = await _app(tester, '/employee-logins');
    expect(find.byType(ContentUnavailable), findsOneWidget);
    app.dispose();
    await tester.pumpWidget(const SizedBox());
  });
}
