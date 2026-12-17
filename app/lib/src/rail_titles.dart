import 'app_state.dart';

/// A page's title, in the words the server's rail uses for that route.
///
/// The rail is one list that the web, the phone and this PC all draw. A screen
/// that keeps its own copy of its title is how the two drift apart: this PC
/// said الحضور while the menu beside it said بصمة الحضور. The constant stays as
/// the fallback and is not a second copy to be deleted - a PC that has not
/// fetched the rail yet, or a route the server does not send, keeps the word it
/// always had rather than drawing a blank header.
String railTitle(AppState app, String route, String fallback) =>
    app.navRail.rowFor(route)?.label('ar') ?? fallback;

/// The routes these screens correspond to, spelled exactly as the manifest
/// spells them.
///
/// The desktop does not navigate by URL - the work station puts a screen in
/// front from a flag - so the correspondence has to be written down once, here,
/// instead of being spelled differently in each screen. A route that is not in
/// this table is a route we have not been given yet; it is not guessed, because
/// a wrong string would silently fall back to the constant and look correct.
class RailRoutes {
  const RailRoutes._();

  // Copied from the manifest's own rows (NavMenu.razor), not inferred. A route
  // that is not listed here is one we have not been given; guessing it would
  // fall back to the constant silently and look correct.

  /// بصمة الحضور. Confirmed against the live site too: /attendance, not
  /// /hr/attendance.
  static const attendance = '/attendance';

  /// إشعارات التواصل.
  static const notifications = '/communications/notifications';

  /// إجازة. The payload's own row for this route says إجازة, singular, and the
  /// page he signed off says إجازة too, so this title comes from the rail like
  /// the rest - no exception. The web's hand-written rail is the one that says
  /// الإجازات; that is the web's drift to fix, not a reason for this app to stop
  /// reading the payload. The dialog that asks for a leave day is not this page
  /// and does not take its title from here.
  static const leave = '/leave';

  /// العملاء.
  static const clients = '/clients';

  /// المشاريع. Note the rail's own group header for this section is مشاريعي,
  /// which is not a row and must not be used as a page title.
  static const projects = '/projects';

  /// خطوط الخدمة.
  static const serviceLines = '/control-panel/service-lines';

  /// آخر دخول للموظفين.
  static const employeeLogins = '/employee-logins';

  /// خط السير - the board the work station draws.
  static const productionBoard = '/production-board';
}
