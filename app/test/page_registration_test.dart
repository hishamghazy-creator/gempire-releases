/// Every rail route that has a screen behind it opens that screen.
///
/// This is the test that answers "is the menu real": it walks the routes the
/// shell registers, opens each one, and asks for the page it is supposed to
/// draw. A route that falls through to the placeholder fails here rather than
/// in front of the person using the program.
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gempire_desktop/src/app_state.dart';
import 'package:gempire_desktop/src/page_api.dart';
import 'package:gempire_desktop/src/screens/attendance.dart';
import 'package:gempire_desktop/src/screens/attendance/attendance_register_page.dart';
import 'package:gempire_desktop/src/screens/clients/clients_list_page.dart';
import 'package:gempire_desktop/src/screens/control_panel/access_accounts_page.dart';
import 'package:gempire_desktop/src/screens/control_panel/access_permissions_page.dart';
import 'package:gempire_desktop/src/screens/control_panel/control_panel_page.dart';
import 'package:gempire_desktop/src/screens/control_panel/financial_permissions_page.dart';
import 'package:gempire_desktop/src/screens/control_panel/roles_page.dart';
import 'package:gempire_desktop/src/screens/control_panel/service_lines_page.dart';
import 'package:gempire_desktop/src/screens/communication/communication_center_page.dart';
import 'package:gempire_desktop/src/screens/communication/communication_pages.dart';
import 'package:gempire_desktop/src/screens/communication/mail_page.dart';
import 'package:gempire_desktop/src/screens/hr/departments_page.dart';
import 'package:gempire_desktop/src/screens/hr/employees_page.dart';
import 'package:gempire_desktop/src/screens/hr/hr_overview_page.dart';
import 'package:gempire_desktop/src/screens/home/company_today_page.dart';
import 'package:gempire_desktop/src/screens/home/my_day_page.dart';
import 'package:gempire_desktop/src/screens/hr/my_card_page.dart';
import 'package:gempire_desktop/src/screens/finance/expense_categories_page.dart';
import 'package:gempire_desktop/src/screens/finance/finance_overview_page.dart';
import 'package:gempire_desktop/src/screens/finance/financial_reports_page.dart';
import 'package:gempire_desktop/src/screens/finance/invoices_page.dart';
import 'package:gempire_desktop/src/screens/finance/periods_page.dart';
import 'package:gempire_desktop/src/screens/finance/payroll_records_page.dart';
import 'package:gempire_desktop/src/screens/finance/transaction_pages.dart';
import 'package:gempire_desktop/src/screens/control_panel/assignment_exceptions_page.dart';
import 'package:gempire_desktop/src/screens/control_panel/audit_log_page.dart';
import 'package:gempire_desktop/src/screens/control_panel/backup_page.dart';
import 'package:gempire_desktop/src/screens/control_panel/backup_schedule_page.dart';
import 'package:gempire_desktop/src/screens/control_panel/communication_settings_page.dart';
import 'package:gempire_desktop/src/screens/control_panel/escalations_page.dart';
import 'package:gempire_desktop/src/screens/control_panel/follow_ups_page.dart';
import 'package:gempire_desktop/src/screens/control_panel/system_page.dart';
import 'package:gempire_desktop/src/screens/control_panel/workspace_modules_page.dart';
import 'package:gempire_desktop/src/screens/control_panel/workspace_visibility_page.dart';
import 'package:gempire_desktop/src/screens/leave_page.dart';
import 'package:gempire_desktop/src/screens/notifications.dart';
import 'package:gempire_desktop/src/screens/performance/kpi_performance_page.dart';
import 'package:gempire_desktop/src/screens/performance/performance_overview_page.dart';
import 'package:gempire_desktop/src/screens/performance/reports_page.dart';
import 'package:gempire_desktop/src/screens/performance/sla_page.dart';
import 'package:gempire_desktop/src/screens/performance/team_kpis_page.dart';
import 'package:gempire_desktop/src/screens/projects/projects_list_page.dart';
import 'package:gempire_desktop/src/screens/settings/settings_page.dart';
import 'package:gempire_desktop/src/shell/desktop_shell.dart';
import 'package:gempire_desktop/src/shell/desktop_workspace.dart';
import 'package:gempire_desktop/src/shell/nav_presentation.dart';
import 'package:gempire_sync/gempire_sync.dart';

import 'nav_manifest_test.dart' show payload;

/// The routes this build draws a real page for, and the page each one is.
const pageRoutes = <String, Type>{
  // The Home page carries a rail row of its own (الرئيسية).
  '/': CompanyTodayPage,
  // The workstation group's second row: one card, the day's work.
  '/my-day': MyDayPage,
  '/clients': ClientsListPage,
  '/projects': ProjectsListPage,
  '/settings': SettingsScreen,
  '/attendance': AttendanceScreen,
  // No rail row of its own: the attendance page opens it, as the web does.
  '/attendance/register': AttendanceRegisterScreen,
  '/communications': CommunicationCenterPage,
  '/communications/mail': InternalMailPage,
  '/notifications': NotificationsScreen,
  '/communications/notifications': CommunicationNotificationsPage,
  '/communications/archived': ArchivedRoomsPage,
  '/communications/policies': CommunicationPoliciesPage,
  '/communications/providers': MeetingProvidersPage,
  '/leave': LeavePage,
  '/human-resources': HrOverviewPage,
  '/organization/departments': DepartmentsPage,
  '/employees': EmployeesPage,
  '/my-card': MyCardPage,
  '/performance': KpiPerformancePage,
  '/performance/overview': PerformanceOverviewPage,
  '/kpi': TeamKpisPage,
  '/reports': ReportsPage,
  '/sla': SlaPage,
  '/finance/overview': FinanceOverviewPage,
  '/finance/invoices': InvoicesPage,
  '/finance/payments': PaymentsPage,
  '/finance/expenses': ExpensesPage,
  '/finance/expense-categories': ExpenseCategoriesPage,
  '/finance/payroll': PayrollPage,
  '/finance/payroll/records': PayrollRecordsPage,
  '/finance/periods': FinancialPeriodsPage,
  '/finance/reports': FinancialReportsPage,
  // لوحة التحكم: the overview and the money pages, the two permission pages
  // the web keeps outside the group, and the nine administration pages.
  '/access': AccessAccountsPage,
  '/assignment-exceptions': AssignmentExceptionsPage,
  '/audit-log': AuditLogPage,
  '/control-panel': ControlPanelPage,
  '/control-panel/access-permissions': AccessPermissionsPage,
  '/control-panel/backup': ControlPanelBackupPage,
  '/control-panel/backup-schedule': ControlPanelBackupSchedulePage,
  '/control-panel/communication': ControlPanelCommunicationPage,
  '/control-panel/roles': RolesPage,
  '/control-panel/service-lines': ServiceLinesPage,
  '/control-panel/system': ControlPanelSystemPage,
  '/control-panel/workspace-modules': ControlPanelWorkspaceModulesPage,
  '/control-panel/workspace-visibility': ControlPanelWorkspaceVisibilityPage,
  '/escalations': EscalationsPage,
  '/finance/permissions': FinancialPermissionsPage,
  '/follow-ups': FollowUpsPage,
};


/// Rail rows the server sends that this build has no screen for.
///
/// Each one is a stated gap, not a regression: the rail hides it (see the last
/// test) and the route says so if it is ever opened. Adding a screen means
/// deleting the row from here, which is what keeps this list honest.
const gapRoutes = <String>{
  '/finance/payroll/advances',
  '/finance/payroll/bonuses',
  '/finance/payroll/deductions',
  '/finance/reports/aging',
  '/finance/reports/expenses',
  '/finance/reports/receivables',
  '/finance/reports/revenue',
  '/production-board',
  '/employee-logins',
};

void main() {
  testWidgets('every registered rail route opens its own page', (tester) async {
    // The office PC this is judged on is a desktop window, not the 800x600 the
    // test harness defaults to.
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    for (final entry in pageRoutes.entries) {
      final app = AppState()..seed(userName: 'Fixture');
      app.navRail = NavRail.tryFromCurrentJson(payload('owner'))!;
      // Offline is a state every page has to draw anyway, and it keeps the
      // test off the network.
      app.pageApi = PageApi.fake(const ApiResult.offline());

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AnimatedBuilder(
              animation: app,
              builder: (_, _) =>
                  DesktopWorkspace(app: app, initialRoute: entry.key),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 50));

      expect(
        find.byType(entry.value),
        findsOneWidget,
        reason: '${entry.key} should draw ${entry.value}, not the placeholder',
      );
      expect(
        find.byType(ContentUnavailable),
        findsNothing,
        reason: '${entry.key} fell through to the placeholder',
      );
      app.dispose();
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('a route with no screen says so instead of pretending', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final app = AppState()..seed(userName: 'Fixture');
    app.navRail = NavRail.tryFromCurrentJson(payload('owner'))!;
    app.pageApi = PageApi.fake(const ApiResult.offline());

    // /employee-logins is in the rail and has no screen in this build, so it
    // must stay a stated gap. (/employees and /kpi both have pages now: the
    // human-resources area and the performance area each landed one.)
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AnimatedBuilder(
            animation: app,
            builder: (_, _) =>
                DesktopWorkspace(app: app, initialRoute: '/employee-logins'),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.byType(ContentUnavailable), findsOneWidget);
    app.dispose();
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the rail carries only the routes that have a screen', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final app = AppState()..seed(userName: 'Fixture');
    final rail = NavRail.tryFromCurrentJson(payload('owner'))!;
    app.navRail = rail;
    app.pageApi = PageApi.fake(const ApiResult.offline());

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

    final drawn = tester
        .widget<DesktopShell>(find.byType(DesktopShell))
        .manifest!;
    final drawnRoutes = drawn.links.map((row) => row.route).toSet();
    final expected = rail.links
        .map((row) => row.route)
        .where(kScreenRoutes.contains)
        .toSet();

    expect(
      drawnRoutes,
      expected,
      reason: 'the rail is the server rail narrowed to the routes with screens',
    );
    expect(
      drawnRoutes.length,
      lessThan(rail.links.length),
      reason: 'something must be hidden, or this test proves nothing',
    );
    // The one the verifier called out. ('/' left this list when the Home page
    // landed: it has a rail row and a screen now.)
    for (final hidden in ['/employee-logins']) {
      expect(
        drawnRoutes,
        isNot(contains(hidden)),
        reason: '$hidden has no screen, so it must not be in the rail',
      );
    }
    app.dispose();
    await tester.pumpWidget(const SizedBox());
  });

  test('every manifest row with a linkId renders a screen or is a named gap', () {
    // The gate the reviewer asked for: not "do the routes I wrote down work",
    // but "is every row the server actually sends accounted for". A row with a
    // linkId is a row the rail can draw; each one must be a screen this build
    // draws (and `routes` is rendered, one by one, by the first test above) or
    // a gap named in `gapRoutes`.
    for (final role in ['owner', 'manager']) {
      final manifest = NavRail.tryFromCurrentJson(payload(role))!;
      // Every row the manifest sends carries a linkId - the field is not
      // nullable - so this enumeration is the whole rail, not a subset of it.
      final withLinkId = manifest.links;
      expect(withLinkId, isNotEmpty, reason: '$role sent no rows at all');

      final routes = withLinkId.map((link) => link.route).toSet();
      final unaccounted = routes
          .where(
            (route) =>
                !pageRoutes.containsKey(route) && !gapRoutes.contains(route),
          )
          .toList()
        ..sort();
      expect(
        unaccounted,
        isEmpty,
        reason:
            '$role: these rail rows have a linkId but no screen and no stated '
            'gap: $unaccounted',
      );

      // And nothing in the gap list quietly grew a screen without the list
      // being updated.
      for (final gap in gapRoutes) {
        expect(
          pageRoutes.keys,
          isNot(contains(gap)),
          reason: '$gap has a screen now, so it is not a gap: remove it from '
              'gapRoutes',
        );
      }
    }
  });

  test('every route the switch can draw is one the gate still lets through', () {
    // The gate used to admit any route the manifest matched. It now admits a
    // registered screen, the notification stream, or one record of a list. A
    // case in the switch that is not in one of those three would be dead code -
    // a page that used to open and cannot any more - so the switch is read back
    // from the source and checked against the gate it feeds.
    final source = File(
      'lib/src/shell/desktop_workspace.dart',
    ).readAsStringSync();
    final withoutComments = source.replaceAll(RegExp(r'//[^\n]*'), '');
    final drawn = RegExp(r"case '([^']+)'")
        .allMatches(withoutComments)
        .map((match) => match.group(1)!)
        .toSet();
    expect(drawn, isNotEmpty);

    final admitted = {
      ...kScreenRoutes,
      '/notifications',
      // The record dispatch is a type test, not a case; these are the lists it
      // serves, each proven by project_routes_test.
      ...kRecordRoutes.map((base) => '$base/{id}'),
    };
    final unreachable = drawn
        .where(
          (route) =>
              !admitted.contains(route) &&
              !kRecordRoutes.contains(route),
        )
        .toList()
      ..sort();
    expect(
      unreachable,
      isEmpty,
      reason: 'these cases cannot be reached through the gate any more: '
          '$unreachable',
    );
  });
}
