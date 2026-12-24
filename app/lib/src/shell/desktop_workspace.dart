import 'dart:async';

import 'package:flutter/material.dart';
import 'package:gempire_sync/gempire_sync.dart';

import '../app_state.dart';
import '../board_mirror.dart';
import '../screens/attendance.dart';
import '../screens/attendance/attendance_register_page.dart';
import '../screens/board.dart';
import '../screens/clients/client_page.dart';
import '../screens/clients/clients_list_page.dart';
import '../screens/control_panel/access_accounts_page.dart';
import '../screens/control_panel/access_permissions_page.dart';
import '../screens/control_panel/assignment_exceptions_page.dart';
import '../screens/control_panel/audit_log_page.dart';
import '../screens/control_panel/backup_page.dart';
import '../screens/control_panel/backup_schedule_page.dart';
import '../screens/control_panel/communication_settings_page.dart';
import '../screens/control_panel/control_panel_page.dart';
import '../screens/control_panel/escalations_page.dart';
import '../screens/control_panel/financial_permissions_page.dart';
import '../screens/control_panel/follow_ups_page.dart';
import '../screens/control_panel/roles_page.dart';
import '../screens/control_panel/service_lines_page.dart';
import '../screens/control_panel/system_page.dart';
import '../screens/control_panel/workspace_modules_page.dart';
import '../screens/control_panel/workspace_visibility_page.dart';
import '../screens/communication/comm_models.dart';
import '../screens/communication/communication_center_page.dart';
import '../screens/communication/communication_pages.dart';
import '../screens/communication/mail_page.dart';
import '../screens/hr/departments_page.dart';
import '../screens/hr/employees_page.dart';
import '../screens/hr/hr_overview_page.dart';
import '../screens/hr/my_card_page.dart';
import '../screens/finance/expense_categories_page.dart';
import '../screens/finance/finance_overview_page.dart';
import '../screens/finance/financial_reports_page.dart';
import '../screens/finance/invoices_page.dart';
import '../screens/finance/periods_page.dart';
import '../screens/finance/payroll_records_page.dart';
import '../screens/finance/transaction_pages.dart';
import '../screens/home/company_today_page.dart';
import '../screens/home/my_day_page.dart';
import '../screens/leave_page.dart';
import '../screens/notifications.dart';
import '../screens/offline/offline_copy.dart';
import '../screens/offline/offline_notice.dart';
import '../screens/performance/kpi_performance_page.dart';
import '../screens/performance/performance_overview_page.dart';
import '../screens/performance/reports_page.dart';
import '../screens/performance/sla_page.dart';
import '../screens/performance/team_kpis_page.dart';
import '../screens/projects/project_page.dart';
import '../screens/projects/projects_list_page.dart';
import '../screens/settings/settings_kit.dart' show settingsWhen;
import '../screens/settings/settings_page.dart';
import '../screens/settings/settings_strings.dart';
import '../i18n/loc.dart';
import '../settings/display_prefs.dart';
import '../strings.dart';
import 'board_mount.dart';
import 'desktop_shell.dart';
import 'nav_presentation.dart';
import 'scoped_projects.dart';
import 'workspace_chrome.dart';

/// The routes this build has a real screen for.
///
/// The rail is the server's, 57 items for the owner, and the desktop has
/// screens for a fraction of them. An item whose screen does not exist yet is
/// left out of the rail rather than drawn and then answered with a placeholder:
/// a menu that opens a stated gap is worse than a shorter menu that works, and
/// the person judging this should be able to press anything he can see.
///
/// Adding a route here is the only way it appears. It is a decision, not an
/// accident, and the page-registration test holds both halves of it: a route in
/// this set must open its screen, and a route outside it must stay out of the
/// rail.
const kScreenRoutes = <String>{
  // The Home page, card for card with the web's "/". It has a rail row of its
  // own (الرئيسية), so it belongs in the set.
  '/',
  '/production-board',
  // أعمال اليوم: the work station group's second row. The web draws one card
  // on it - the eyebrow, the title and the day's work - and so does this
  // build, so the row appears instead of being hidden.
  '/my-day',
  '/clients',
  // "مشاريعي" on the web: a rail row, and the list every project page is
  // reached from.
  '/projects',
  '/attendance',
  // The register sheet behind the attendance page's door. No rail row of its
  // own, on the web either: the punch page links to it.
  '/attendance/register',
  '/communications',
  '/communications/mail',
  '/communications/notifications',
  '/communications/archived',
  '/communications/policies',
  '/communications/providers',
  '/leave',
  // The human-resources section, screen for screen with the web's rail group.
  '/human-resources',
  '/organization/departments',
  '/employees',
  '/my-card',
  '/performance',
  '/performance/overview',
  '/kpi',
  '/reports',
  '/sla',
  '/finance',
  '/finance/overview',
  '/finance/invoices',
  '/finance/payments',
  '/finance/expenses',
  '/finance/expense-categories',
  '/finance/payroll',
  '/finance/payroll/records',
  '/finance/periods',
  '/finance/reports',
  // The لوحة التحكم group, screen for screen with the web's rail.
  '/control-panel/communication',
  '/control-panel/backup',
  '/control-panel/backup-schedule',
  '/control-panel/workspace-modules',
  '/control-panel/workspace-visibility',
  '/control-panel/system',
  // The work and log rows the web keeps outside the group but on the rail.
  '/escalations',
  '/follow-ups',
  '/assignment-exceptions',
  '/audit-log',
  // الإعدادات. A rail row on the web too: the group and the row are both
  // الإعدادات, so it must open and appear.
  '/settings',
  // لوحة التحكم: the privileged administration group. The overview, the two
  // pages behind its cards that this build draws, and the two permission
  // pages the web keeps outside the group (/access under identity, and the
  // financial permissions under finance).
  '/control-panel',
  '/control-panel/access-permissions',
  '/control-panel/roles',
  '/control-panel/service-lines',
  '/access',
  '/finance/permissions',
};

/// The routes that belong to one record: `/clients/{id}`, `/projects/{id}`.
///
/// The web gives none of these a rail row - the rail keeps the list selected
/// and the back arrow returns to it - so none of them is in [kScreenRoutes],
/// and a bare route outside this set stays a stated gap. A record route opens
/// only when the id is a number: `/projects/25` is a page, `/projects/abc` is
/// not, and neither is a route with no screen behind it.
const kRecordRoutes = <String>{'/clients', '/projects'};

/// The list a record route belongs to, and the record's id, or null when the
/// route is not `{list}/{number}`.
({String list, int id})? recordRouteOf(String route) {
  for (final base in kRecordRoutes) {
    if (!route.startsWith('$base/')) continue;
    final rest = route.substring(base.length + 1);
    if (rest.isEmpty || rest.contains('/')) return null;
    final id = int.tryParse(rest);
    if (id == null || id <= 0) return null;
    return (list: base, id: id);
  }
  return null;
}

/// Only registered pages get a body. The manifest, not this registration
/// point, decides the title, link, visible group and access for each account.
class DesktopWorkspace extends StatefulWidget {
  const DesktopWorkspace({
    super.key,
    required this.app,
    this.boardDataFactory,
    this.initialRoute = '/production-board',
    this.initialArabic = true,
    this.prefs,
  });
  final AppState app;
  final BoardDataFactory? boardDataFactory;

  /// This PC's display choices. Null means the app's own instance; a test
  /// passes its own with an in-memory store, the same way the settings page
  /// does, because the real one reaches the OS key store.
  final DisplayPrefs? prefs;

  /// The route the workspace opens on. The app opens on the work station; a
  /// test opens straight onto the page it is checking.
  final String initialRoute;

  /// The language the workspace opens in. Arabic is what the company reads;
  /// a frame of the English side asks for English instead of tapping through
  /// the menu for it.
  final bool initialArabic;

  @override
  State<DesktopWorkspace> createState() => _DesktopWorkspaceState();
}

class _DesktopWorkspaceState extends State<DesktopWorkspace> {
  /// The workspace's language, read from this PC's own choice before the first
  /// frame (main() loads the display preferences ahead of the workspace).
  ///
  /// English unless the person chose Arabic here: he asked for the program to
  /// open in English every time, and the old hardcoded `true` meant a restart
  /// threw the choice away and came back in Arabic. [initialArabic] is kept for
  /// the frame harnesses, which ask for a language explicitly; initState reads
  /// the stored choice over it.
  DisplayPrefs get _prefs => widget.prefs ?? DisplayPrefs.instance;
  bool _arabic = false;
  BoardMount? _boardMount;
  int _mailUnread = 0;
  Timer? _mailBadge;
  AppState get app => widget.app;

  @override
  void initState() {
    super.initState();
    // The language this PC chose, read before the first frame. main() has
    // already loaded the preferences, so this is the stored choice rather than
    // the default; a workspace built on its own still gets English.
    _arabic = _prefs.arabic;
    // One answer to "is the program in Arabic" for the whole program: the
    // pages read the web's table through [webAr], and it has to agree with the
    // rail's own switch or half a screen would be in one language.
    webArabicActive = _arabic;
    _bindBoard();
    unawaited(app.refreshWebRailVersion());
    unawaited(_refreshMailBadge());
    // The display choices this PC keeps are read before the first frame that
    // can animate or lock, so a person who turned motion off does not see one
    // animation while the setting loads.
    unawaited(_applyDisplayPrefs());
    // The web refreshes the mail count on navigation; a desktop window stays
    // open for hours, so it asks again on a slow timer instead. Two minutes is
    // a courtesy badge, not a poll of the mailbox.
    _mailBadge = Timer.periodic(
      const Duration(minutes: 2),
      (_) => unawaited(_refreshMailBadge()),
    );
  }

  /// The Inbox unread count on the mail icon. A failed read leaves the last
  /// known number alone and never invents one.
  Future<void> _refreshMailBadge() async {
    final api = app.pageApi;
    if (api == null) return;
    final result = await api.get('/internal/mail/folders');
    if (!mounted || result.kind != ApiResultKind.ok) return;
    final counts = MailFolderCounts.fromJson(result.json);
    final unread = counts?.inboxUnread ?? 0;
    if (unread != _mailUnread) setState(() => _mailUnread = unread);
  }

  void _bindBoard() {
    _boardMount?.dispose();
    _boardMount = BoardMount(
      app,
      widget.boardDataFactory ??
          (state) => MirrorBoardData(state, arabic: _arabic),
    );
  }

  @override
  void didUpdateWidget(DesktopWorkspace oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.app, app) ||
        oldWidget.boardDataFactory != widget.boardDataFactory) {
      _bindBoard();
    }
  }

  @override
  void dispose() {
    _mailBadge?.cancel();
    _boardMount?.dispose();
    super.dispose();
  }

  /// The server's rail, in the server's order, with the items that have no
  /// screen behind them left out. Titles still come from the full rail, so a
  /// screen keeps the server's word for its route.
  NavRail get _visibleRail {
    final rail = app.navRail;
    if (rail.isEmpty) return rail;
    final rows = <NavRow>[
      ...rail.standalone,
      for (final group in rail.groups) ...group.rows,
    ];
    return NavRail.fromRows(
      rows.where((row) => kScreenRoutes.contains(row.route)).toList(),
    );
  }

  /// Reads this PC's display choices from its store. A store that refuses
  /// leaves the defaults in place; nothing here can take the window down.
  ///
  /// The language was already read when this widget was built, because main()
  /// loads the preferences before the workspace exists; this call makes sure a
  /// workspace built on its own (a test, a shell without main) has them too.
  ///
  /// Deliberately no setState: `DisplayPrefs` is a notifier the build already
  /// listens to, and forcing a rebuild from here would re-run the shell's
  /// `didUpdateWidget` before the first frame settles - which resets a route
  /// the rail does not carry (`/employee-logins` and the like) back to the
  /// first row, and the placeholder that route is supposed to draw would
  /// never appear.
  Future<void> _applyDisplayPrefs() async {
    await _prefs.load();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _prefs,
    // تقليل الحركة في مساحة العمل: one switch, applied around the whole
    // workspace, so every screen that asks the framework for a duration gets
    // zero - including pages that never heard of the setting.
    builder: (context, child) {
      final media = MediaQuery.of(context);
      return MediaQuery(
        data: media.copyWith(
          disableAnimations:
              media.disableAnimations || _prefs.reduceMotion,
        ),
        child: child!,
      );
    },
    child: DesktopShell(
    manifest: _visibleRail,
    arabic: _arabic,
    onLanguage: () {
      setState(() {
        _arabic = !_arabic;
        webArabicActive = _arabic;
      });
      // Kept on this PC, so the next start opens in the language he left it in
      // rather than in the build's default.
      unawaited(_prefs.saveArabic(_arabic));
      _boardMount?.updateExisting((board) {
        if (board is MirrorBoardData) board.setArabic(_arabic);
      });
    },
    chromeTheme: workspaceTheme,
    colors: workspaceColors,
    icons: workspaceIcon,
    brandMark: workspaceBrand(),
    body: _bodyWithSessionBar,
    initialRoute: widget.initialRoute,
    accountName: app.userName,
    online: app.online,
    mailUnread: _mailUnread,
    syncLabel: _syncLabel,
    unread: app.unreadNotifications,
    notifications: [
      for (final n in app.notifications.take(5))
        (
          kind: _arabic
              ? arTrigger(n.triggerType)
              : n.triggerType.replaceAll('_', ' '),
          title:
              (n.relatedTaskId == null
                  ? null
                  : app.taskById(n.relatedTaskId!)?.title) ??
              (_arabic ? En.tr(Ar.notifications, En.notifications) : 'Notification'),
          time: _arabic ? arDate(n.createdAt) : n.createdAt,
        ),
    ],
    onSignOut: () => unawaited(_confirmSignOut(context)),
    onSleep: app.lockNow,
    onSyncDetails: () => unawaited(_syncDetails(context)),
    loadProjects: () => readScopedProjects(app.pageApi),
    version: app.webRailVersion,
    ),
  );

  String get _syncLabel {
    final base = app.queued > 0
        ? (_arabic
              ? '${app.queued} ${En.tr(Ar.queued, En.queued)}'
              : '${app.queued} waiting to sync')
        : app.lastSync == null
        ? (_arabic ? 'المزامنة لسه ما تمتّش' : 'Not synced yet')
        : (_arabic ? 'تمت مزامنة كل التغييرات' : 'All changes synced');
    if (!_prefs.syncDiagnostics) return base;
    // عرض تشخيصات المزامنة: the same line, plus when it last landed and what
    // is still queued. The bar carries it, so the switch has a visible effect
    // on every screen rather than only on the page that set it.
    final when = app.lastSync == null ? '—' : settingsWhen(app.lastSync!);
    return _arabic
        ? '$base · ${En.tr(Ar.lastSync, En.lastSync)} $when · ${ArSettings.inQueue(app.queued)}'
        : '$base · last sync $when · ${app.queued} waiting';
  }

  /// The page, with the expired-session bar above it when the server has
  /// refused the session. The page itself keeps drawing from the encrypted
  /// file, so the person does not lose the record he was looking at.
  Widget _bodyWithSessionBar(
    BuildContext context,
    ShellDestination destination,
    bool arabic,
    VoidCallback onBack,
  ) {
    final page = _body(context, destination, arabic, onBack);
    if (!app.sessionExpired) return page;
    return Column(
      children: [
        _SessionExpiredBar(arabic: arabic, onSignIn: app.requestSignIn),
        Expanded(child: page),
      ],
    );
  }

  /// The page, with the line's own state above it.
  ///
  /// Every registered screen passes through here, so no page can be the one
  /// that forgets to say the line is gone. The strip states the fact and what
  /// this screen can hold; the page underneath states what it has saved.
  Widget _body(
    BuildContext context,
    ShellDestination destination,
    bool arabic,
    VoidCallback onBack,
  ) {
    final page = _pageBody(context, destination, arabic, onBack);
    if (app.online) {
      return OfflineScope(online: true, lastSync: app.lastSync, child: page);
    }
    return OfflineScope(
      online: false,
      lastSync: app.lastSync,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          OfflineNotice.forRoute(
            route: destination.route,
            arabic: arabic,
            lastSync: app.lastSync,
            // The strip asks the store, not the route's type: a carried route
            // only claims a saved copy when this PC actually holds rows of
            // that type (StoredRows, wired by the store owner).
            hasSavedRows: StoredRows.hasForRoute(destination.route),
          ),
          Expanded(child: page),
        ],
      ),
    );
  }

  Widget _pageBody(
    BuildContext context,
    ShellDestination destination,
    bool arabic,
    VoidCallback onBack,
  ) {
    // A registered screen opens even without a rail row of its own: the
    // register sheet is reached from the attendance page, exactly as the web
    // reaches it, so it must not fall through to the placeholder.
    // The rail's own link is deliberately not part of this test. A route used
    // to be allowed whenever the manifest matched it, which let any path under
    // a rail row (/clients/anything, /projects/abc) through the door and out
    // the other side as a placeholder. What opens now is a registered screen,
    // the general notification stream, or one record of a list with a numeric
    // id - nothing else.
    // A page that draws a tile which opens another page asks the shell for the
    // route, so the rail's own selection moves with it and the back arrow
    // returns here. Defined before the gate because the settings page is
    // registered even without a session.
    void open(String route) => ShellNavigator.maybeOf(context)?.open(route);
    final record = recordRouteOf(destination.route);
    final allowed =
        kScreenRoutes.contains(destination.route) ||
        destination.route == '/notifications' ||
        record != null;
    final api = app.pageApi;
    if (allowed) {
      switch (destination.route) {
        case '/production-board':
          return BoardScreen(
            app: app,
            data: _boardMount?.acquire(),
            showLegacyAppBar: false,
          );
        case '/attendance':
          return AttendanceScreen(app: app, onBack: onBack);
        case '/attendance/register':
          if (api != null) {
            return AttendanceRegisterScreen(api: api, arabic: arabic);
          }
        case '/notifications':
          return NotificationsScreen(app: app, onBack: onBack);
        case '/settings':
          // Every card on this page that lives on this PC works without a
          // session; the two that read the server say so when `api` is null.
          return SettingsScreen(app: app, api: api, onOpen: open);
      }
      // Everything below reads the server, so it needs a session. Without one
      // the placeholder says so, instead of a page drawing its own error.
      if (api != null) {
        // A record's own page is not a rail row of its own: the web's route is
        // /clients/{id} or /projects/{id}, the rail keeps the list selected,
        // and the back arrow returns to the list. The id comes from the route
        // through [recordRouteOf], never from a guess.
        if (record?.list == '/clients') {
          return ClientPage(api: api, clientId: record!.id, onBack: onBack);
        }
        if (record?.list == '/projects') {
          return ProjectPage(api: api, projectId: record!.id, onBack: onBack);
        }
        switch (destination.route) {
          case '/':
            return CompanyTodayPage(
              app: app,
              api: api,
              onOpen: open,
              quickChoices: kScreenRoutes,
            );
          case '/my-day':
            return MyDayPage(
              api: api,
              userId: app.account?['user_id'] as int?,
            );
          case '/projects':
            return ProjectsListPage(
              api: api,
              onOpen: (id) => open('/projects/$id'),
              lastSync: app.lastSync,
            );
          case '/clients':
            return ClientsListPage(
              api: api,
              onOpen: (id) => open('/clients/$id'),
              lastSync: app.lastSync,
            );
          case '/leave':
            return LeavePage(app: app, api: api);
          case '/human-resources':
            return HrOverviewPage(api: api, onOpen: open);
          case '/employees':
            return EmployeesPage(api: api);
          case '/my-card':
            return MyCardPage(api: api);
          case '/organization/departments':
            return DepartmentsPage(api: api);
          case '/performance':
            return KpiPerformancePage(api: api);
          case '/performance/overview':
            return PerformanceOverviewPage(api: api, onOpen: open);
          case '/kpi':
            return TeamKpisPage(api: api);
          case '/reports':
            return ReportsPage(api: api);
          case '/sla':
            return SlaPage(api: api);
          case '/communications':
            return CommunicationCenterPage(
              api: api,
              currentUserId: app.account?['user_id'] as int?,
            );
          case '/communications/mail':
            return InternalMailPage(
              api: api,
              onUnreadChanged: (unread) {
                if (unread != _mailUnread) setState(() => _mailUnread = unread);
              },
            );
          // The web keeps two lists: /notifications is the general stream and
          // /communications/notifications is only what the communication
          // center raised. The rail's item is the second one.
          case '/communications/notifications':
            return CommunicationNotificationsPage(api: api);
          case '/communications/archived':
            return ArchivedRoomsPage(api: api);
          case '/communications/policies':
            return CommunicationPoliciesPage(api: api);
          case '/communications/providers':
            return MeetingProvidersPage(api: api);
          case '/control-panel/communication':
            return ControlPanelCommunicationPage(api: api);
          case '/control-panel/backup':
            return ControlPanelBackupPage(api: api);
          case '/control-panel/backup-schedule':
            return ControlPanelBackupSchedulePage(api: api);
          case '/control-panel/workspace-modules':
            return ControlPanelWorkspaceModulesPage(api: api);
          case '/control-panel/workspace-visibility':
            return ControlPanelWorkspaceVisibilityPage(api: api);
          case '/control-panel/system':
            return ControlPanelSystemPage(api: api);
          case '/escalations':
            return EscalationsPage(api: api);
          case '/follow-ups':
            return FollowUpsPage(api: api);
          case '/assignment-exceptions':
            return AssignmentExceptionsPage(api: api);
          case '/audit-log':
            return AuditLogPage(api: api);
          case '/finance':
          case '/finance/overview':
            return FinanceOverviewPage(api: api, onOpen: open);
          case '/finance/invoices':
            return InvoicesPage(api: api);
          case '/finance/payments':
            return PaymentsPage(api: api);
          case '/finance/expenses':
            return ExpensesPage(api: api);
          case '/finance/expense-categories':
            return ExpenseCategoriesPage(api: api, onOpen: open);
          case '/finance/payroll':
            return PayrollPage(api: api);
          case '/finance/payroll/records':
            return PayrollRecordsPage(api: api);
          case '/finance/periods':
            return FinancialPeriodsPage(api: api);
          case '/finance/reports':
            return FinancialReportsPage(api: api);
          // /finance/permissions: the money grants, one user at a time.
          case '/finance/permissions':
            return FinancialPermissionsPage(api: api);
          // لوحة التحكم: the overview reads the same six endpoints the web
          // reads, and a card whose page this build has no screen for is drawn
          // without a press rather than opening a stated gap.
          case '/control-panel':
            return ControlPanelPage(
              api: api,
              onOpen: open,
              hasScreen: kScreenRoutes.contains,
            );
          case '/control-panel/service-lines':
            return ServiceLinesPage(api: api);
          case '/control-panel/roles':
            return RolesPage(api: api);
          case '/control-panel/access-permissions':
            return AccessPermissionsPage(api: api);
          // الحسابات والأمان: every employee's sign-in account and sessions.
          case '/access':
            return AccessAccountsPage(api: api);
          // /kpi is registered now: the adapter that fills the eleven-column
          // table reads the server's own KpiRow fields, so the page draws real
          // figures instead of an empty table.
        }
      }
    }
    final title = destination.label == null
        ? null
        : arabic
        ? destination.label!.ar
        : destination.label!.en;
    return ContentUnavailable(
      title: title,
      arabic: arabic,
      waitingForMenu: app.navRail.isEmpty,
      loadingMenu: app.navLoading,
    );
  }

  Future<void> _confirmSignOut(BuildContext context) async {
    final go = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(_arabic ? En.tr(Ar.signOutTitle, En.signOutTitle) : 'Sign out?'),
        content: Text(
          _arabic
              ? app.queued > 0
                    ? '${En.tr(Ar.signOutWithQueue, En.signOutWithQueue)}\n${app.queued} ${En.tr(Ar.queued, En.queued)}'
                    : En.tr(Ar.signOutNoQueue, En.signOutNoQueue)
              : 'Any work waiting to sync stays on this device.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(_arabic ? En.tr(Ar.stay, En.stay) : 'Stay'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(_arabic ? En.tr(Ar.signOutAnyway, En.signOutAnyway) : 'Sign out'),
          ),
        ],
      ),
    );
    if (go == true && mounted) await app.signOut();
  }

  Future<void> _syncDetails(BuildContext context) => showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(_arabic ? 'المزامنة' : 'Synchronization'),
      content: Text(_syncLabel),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(_arabic ? 'إغلاق' : 'Close'),
        ),
        FilledButton(
          onPressed: () {
            Navigator.pop(context);
            unawaited(app.syncNow());
          },
          child: Text(_arabic ? En.tr(Ar.syncNow, En.syncNow) : 'Sync now'),
        ),
      ],
    ),
  );
}

/// One line across the workspace when the server refused the session: what
/// happened, that nothing queued was lost, and the way back in. It does not
/// cover the page: the file is still open behind the PIN, and the page still
/// draws from it.
class _SessionExpiredBar extends StatelessWidget {
  const _SessionExpiredBar({required this.arabic, required this.onSignIn});

  final bool arabic;
  final VoidCallback onSignIn;

  @override
  Widget build(BuildContext context) {
    final colors = workspaceColors;
    return Container(
      key: const ValueKey('shell-session-expired'),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: colors.overlay,
        border: Border(bottom: BorderSide(color: colors.border)),
      ),
      child: Row(
        children: [
          Icon(Icons.lock_clock_outlined, size: 18, color: colors.warn),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              arabic
                  ? En.tr(Ar.sessionExpired, En.sessionExpired)
                  : 'Your session expired. Sign in again; nothing queued was lost.',
              style: TextStyle(color: colors.strong, fontSize: 13),
            ),
          ),
          const SizedBox(width: 12),
          FilledButton(
            key: const ValueKey('shell-session-sign-in'),
            onPressed: onSignIn,
            child: Text(arabic ? En.tr(Ar.signIn, En.signIn) : 'Sign in again'),
          ),
        ],
      ),
    );
  }
}

class ContentUnavailable extends StatelessWidget {
  const ContentUnavailable({
    super.key,
    required this.arabic,
    required this.waitingForMenu,
    required this.loadingMenu,
    this.title,
  });
  final String? title;
  final bool arabic, waitingForMenu, loadingMenu;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (title != null)
            Text(title!, style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 10),
          Text(
            loadingMenu
                ? arabic
                      ? 'بنحمّل قائمة الحساب…'
                      : 'Loading your navigation…'
                : waitingForMenu
                ? arabic
                      ? 'القائمة لسه مش متاحة للحساب ده على الجهاز.'
                      : 'Navigation is not available for this account on this device yet.'
                : arabic
                ? 'الصفحة دي لسه مش متاحة في نسخة ويندوز.'
                : 'This page is not available on Windows yet.',
            textAlign: TextAlign.center,
          ),
        ],
      ),
    ),
  );
}
