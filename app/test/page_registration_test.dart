/// Every rail route that has a screen behind it opens that screen.
///
/// This is the test that answers "is the menu real": it walks the routes the
/// shell registers, opens each one, and asks for the page it is supposed to
/// draw. A route that falls through to the placeholder fails here rather than
/// in front of the person using the program.
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gempire_desktop/src/app_state.dart';
import 'package:gempire_desktop/src/page_api.dart';
import 'package:gempire_desktop/src/screens/attendance.dart';
import 'package:gempire_desktop/src/screens/attendance/attendance_register_page.dart';
import 'package:gempire_desktop/src/screens/clients/clients_list_page.dart';
import 'package:gempire_desktop/src/screens/communication/communication_center_page.dart';
import 'package:gempire_desktop/src/screens/communication/communication_pages.dart';
import 'package:gempire_desktop/src/screens/communication/mail_page.dart';
import 'package:gempire_desktop/src/screens/hr/departments_page.dart';
import 'package:gempire_desktop/src/screens/hr/employees_page.dart';
import 'package:gempire_desktop/src/screens/hr/hr_overview_page.dart';
import 'package:gempire_desktop/src/screens/home/company_today_page.dart';
import 'package:gempire_desktop/src/screens/hr/my_card_page.dart';
import 'package:gempire_desktop/src/screens/finance/expense_categories_page.dart';
import 'package:gempire_desktop/src/screens/finance/finance_overview_page.dart';
import 'package:gempire_desktop/src/screens/finance/financial_reports_page.dart';
import 'package:gempire_desktop/src/screens/finance/invoices_page.dart';
import 'package:gempire_desktop/src/screens/finance/periods_page.dart';
import 'package:gempire_desktop/src/screens/finance/payroll_records_page.dart';
import 'package:gempire_desktop/src/screens/finance/transaction_pages.dart';
import 'package:gempire_desktop/src/screens/leave_page.dart';
import 'package:gempire_desktop/src/screens/notifications.dart';
import 'package:gempire_desktop/src/screens/performance/kpi_performance_page.dart';
import 'package:gempire_desktop/src/screens/performance/performance_overview_page.dart';
import 'package:gempire_desktop/src/screens/performance/reports_page.dart';
import 'package:gempire_desktop/src/screens/performance/sla_page.dart';
import 'package:gempire_desktop/src/screens/performance/team_kpis_page.dart';
import 'package:gempire_desktop/src/shell/desktop_shell.dart';
import 'package:gempire_desktop/src/shell/desktop_workspace.dart';
import 'package:gempire_desktop/src/shell/nav_presentation.dart';
import 'package:gempire_sync/gempire_sync.dart';

import 'nav_manifest_test.dart' show payload;

/// The routes this build draws a real page for, and the page each one is.
const routes = <String, Type>{
  // The Home page carries a rail row of its own (الرئيسية).
  '/': CompanyTodayPage,
  '/clients': ClientsListPage,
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
};

void main() {
  testWidgets('every registered rail route opens its own page', (tester) async {
    // The office PC this is judged on is a desktop window, not the 800x600 the
    // test harness defaults to.
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    for (final entry in routes.entries) {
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
}
