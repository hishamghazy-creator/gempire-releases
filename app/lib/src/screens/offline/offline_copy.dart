/// What every screen says when there is no line.
///
/// The rule this file exists to keep: a screen may say what it knows, and it
/// may not say what the server said when the server was never asked. With the
/// internet off, nothing was asked, so nothing may be reported as an answer -
/// no "the server returned no projects", no "no matching people", no empty
/// table that reads like the company has nothing.
///
/// Three things can be true of a screen with no line, and they are three
/// different sentences:
///
/// * the data is one of the types the sync engine carries to this PC, and the
///   screen is showing the copy saved here (say so, and say how fresh it is);
/// * the data is one of those types but nothing has been saved here yet (say
///   so, and say the first sync will bring it);
/// * the data is not a type the engine carries at all, so it is not on this
///   machine and no sync will bring it (say that, plainly, and do not pretend
///   the first sync will fix it).
///
/// The nine types the server's `/sync/capabilities` contract declares, and the
/// only ones `/sync/changes` answers for: employee, client, service, project,
/// monthly_plan, workflow, stage, task, notification. Everything else on the
/// rail - departments, roles, finance, performance, reports, SLA,
/// communication rooms and mail, the attendance register - is not an entity
/// type: the server would have to add it before any of it could be stored
/// here.
library;

/// How much of a screen's data this PC can hold.
enum OfflineClass {
  /// Every figure on the screen is one of the carried types: the board, the
  /// client list, the project list, the directory, the person's own card, the
  /// notification stream.
  carried,

  /// The screen mixes carried rows with figures the server computes: the Home
  /// page's today dashboard draws tasks and notifications from this PC, and
  /// counts the rest on the server.
  mixed,

  /// The screen's data is not an entity type the engine pulls, so no sync will
  /// ever put it here.
  notCarried,

  /// The screen reads nothing from the server: Settings works on this PC.
  local,
}

/// The class of one route, from the route itself.
///
/// This is a table, not a guess: each entry names the carried type it is drawn
/// from, or says the screen's data is not carried. A route that is not in the
/// table is [OfflineClass.notCarried], which is the honest default - claiming a
/// screen shows a saved copy when it does not is the lie this file removes.
OfflineClass offlineClassOf(String route) {
  // `/clients/25` and `/projects/25` are records of the two carried lists.
  if (route.startsWith('/clients/') || route.startsWith('/projects/')) {
    return OfflineClass.carried;
  }
  switch (route) {
    case '/production-board':
    // monthly_plan, workflow, stage, task, project - the board is the one
    // screen this program was built to draw with no line.
    case '/clients':
    // client
    case '/projects':
    // project
    case '/employees':
    // employee
    case '/my-card':
    // employee (the person's own record)
    case '/notifications':
    // notification
    case '/communications/notifications':
      // notification, narrowed to what the communication centre raised
      return OfflineClass.carried;
    case '/':
      // tasks and notifications are here; today's figures are counted by the
      // server.
      return OfflineClass.mixed;
    case '/settings':
      return OfflineClass.local;
    default:
      // /attendance, /attendance/register, /leave, /human-resources,
      // /organization/departments, /performance, /performance/overview, /kpi,
      // /reports, /sla, every /finance route, /communications and its mail,
      // archived, policies and providers pages.
      return OfflineClass.notCarried;
  }
}

/// The one place the offline wording lives, Arabic and English side by side.
abstract final class OfflineCopy {
  /// The strip's heading: the fact, not an apology.
  static String title(bool arabic) =>
      arabic ? 'مفيش اتصال' : 'No connection';

  /// The strip's sentence for a screen whose data this PC holds.
  static String carried(bool arabic) => arabic
      ? 'اللي شايفه هو النسخة المحفوظة على الجهاز، وأي حاجة محتاجة السيرفر '
            'مقفولة لحد ما الاتصال يرجع.'
      : 'What you see is the copy saved on this machine. Anything that needs '
            'the server is closed until the connection comes back.';

  /// The strip's sentence for the Home page, where half is here and half is
  /// counted on the server.
  static String mixed(bool arabic) => arabic
      ? 'المهام والإشعارات من النسخة المحفوظة على الجهاز، وأرقام النهارده '
            'بتتحسب على السيرفر، فمش هتظهر غير لما الاتصال يرجع.'
      : "Tasks and notifications come from the copy saved on this machine. "
            "Today's figures are counted on the server, so they appear when "
            'the connection comes back.';

  /// The strip's sentence for a screen whose data is not carried at all.
  static String notCarried(bool arabic) => arabic
      ? 'البيانات دي ما بتوصلش للجهاز لسه، فهي مش متاحة هنا. متاحة على الموقع '
            'لما الاتصال يرجع.'
      : 'This data does not come to this machine yet, so it is not available '
            'here. It is on the web once the connection comes back.';

  /// The strip's sentence for a screen that needs nothing from the server.
  static String local(bool arabic) => arabic
      ? 'الصفحة دي شغالة من غير اتصال. اللي محتاج السيرفر مقفول لحد ما الاتصال '
            'يرجع.'
      : 'This page works without a connection. Anything that needs the server '
            'is closed until it comes back.';

  /// The strip's body for a route, by its class.
  static String strip(OfflineClass kind, bool arabic) => switch (kind) {
    OfflineClass.carried => carried(arabic),
    OfflineClass.mixed => mixed(arabic),
    OfflineClass.notCarried => notCarried(arabic),
    OfflineClass.local => local(arabic),
  };

  /// How fresh the copy on this PC is. `lastSync` is the engine's own stamp,
  /// never a time this screen invented.
  static String freshness(DateTime lastSync, bool arabic) {
    final when = _stamp(lastSync);
    return arabic
        ? 'آخر مزامنة للنسخة المحفوظة: $when'
        : 'The saved copy was last synced: $when';
  }

  /// Nothing of this is on the machine yet, and the first sync will bring it.
  ///
  /// Written to be read once, out loud: none of this data is saved here, and
  /// the first sync after the connection returns downloads it.
  static String nothingSavedYet(bool arabic) => arabic
      ? 'مفيش حاجة من البيانات دي محفوظة على الجهاز. أول مزامنة بعد رجوع '
            'الاتصال هتنزّلها.'
      : 'None of this data is saved on this machine. The first sync after the '
            'connection returns downloads it.';

  /// The data is not carried, so no sync will bring it.
  static String notOnThisMachine(bool arabic) => arabic
      ? 'البيانات دي مش محفوظة على الجهاز ومش هتنزل عليه بالمزامنة. شوفها على '
            'الموقع لما الاتصال يرجع.'
      : 'This is not saved on this machine and sync does not bring it. See it '
            'on the web once the connection is back.';

  /// The body a screen draws in place of an empty table or a zero, chosen by
  /// the route's own class and by whether it has saved rows to show.
  static String emptyBody({
    required OfflineClass kind,
    required bool arabic,
    required bool hasSavedRows,
  }) {
    if (kind == OfflineClass.notCarried) return notOnThisMachine(arabic);
    if (hasSavedRows) return carried(arabic);
    return nothingSavedYet(arabic);
  }

  /// `2026-12-20 02:15` in the machine's own clock, minute precision: enough
  /// to tell a stale copy from a fresh one, and no timezone argument.
  static String _stamp(DateTime at) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${at.year}-${two(at.month)}-${two(at.day)} '
        '${two(at.hour)}:${two(at.minute)}';
  }
}


/// The types the strip asks about, named exactly as `/sync/capabilities`
/// declares them, so the store can answer without a translation table.
const kCarriedEntityTypes = <String>[
  'employee',
  'client',
  'service',
  'project',
  'monthly_plan',
  'workflow',
  'stage',
  'task',
  'notification',
];

/// The carried types behind each route: the ones the strip asks the store
/// about before it says "this is the copy saved on this machine".
const kRouteEntityTypes = <String, List<String>>{
  '/production-board': ['monthly_plan', 'workflow', 'stage', 'task', 'project'],
  '/clients': ['client'],
  '/projects': ['project'],
  '/employees': ['employee'],
  '/my-card': ['employee'],
  '/notifications': ['notification'],
  '/communications/notifications': ['notification'],
};

/// The one question the strip asks the store: does this PC hold rows of this
/// entity type right now?
///
/// The store owns the answer; the wording owns the sentence. The store agent
/// wires this once, at startup, with its own "are there rows of this type"
/// check:
///
/// ```dart
/// StoredRows.wire((type) => store.countOf(type) > 0);
/// ```
///
/// Until it is wired the strip says nothing is saved here yet, which is the
/// truthful answer for a store that has not reported otherwise - and the board
/// keeps the answer it already had, because its posts live in the SQLite
/// mirror this program ships with.
abstract final class StoredRows {
  /// `(String entityType) -> bool`. The argument is always one of
  /// [kCarriedEntityTypes]. Set once; replaces any previous probe.
  static void wire(bool Function(String entityType) probe) => _probe = probe;

  /// Back to the unwired state. For tests and for sign-out.
  static void reset() => _probe = null;

  static bool Function(String entityType)? _probe;

  /// Whether the strip may say "this is the copy saved on this machine".
  static bool has(String entityType) => _probe?.call(entityType) ?? false;

  /// The answer for a route: any of its carried types has rows here.
  static bool hasForRoute(String route) {
    if (route.startsWith('/clients/')) return has('client');
    if (route.startsWith('/projects/')) return has('project');
    final types = kRouteEntityTypes[route];
    if (types == null) return false;
    if (_probe == null) {
      // Unwired: only the board can vouch for itself, because it draws the
      // posts out of the mirror whether or not the store agent's readers have
      // landed.
      return route == '/production-board';
    }
    return types.any(has);
  }
}
