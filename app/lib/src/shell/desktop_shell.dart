import 'package:flutter/material.dart';

import '../design/desktop_ground.dart';
import 'nav_presentation.dart';
import 'sidebar_rail.dart';
import 'top_bar.dart';

/// Resolved, semantic values passed in from the shared design system.
typedef ShellColors = ({
  Color surface,
  Color bar,
  Color overlay,
  Color border,
  Color strong,
  Color muted,
  Color accent,
  Color selectedFill,
  Color ok,
  Color warn,
  Color badge,
});

typedef ShellDestination = ({String route, String? linkId, NavLabel? label});

/// Lets a page inside the shell ask for another route.
///
/// A page that draws a tile saying "Invoices" has to be able to open invoices,
/// and the shell is the only thing that knows how a route is selected. Handing
/// every page a callback would make each page's constructor carry a piece of
/// the shell; this carries it through the tree instead, so a page that is
/// tested on its own needs nothing from the shell.
class ShellNavigator extends InheritedWidget {
  const ShellNavigator({super.key, required this.open, required super.child});

  final void Function(String route) open;

  static ShellNavigator? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ShellNavigator>();

  @override
  bool updateShouldNotify(ShellNavigator oldWidget) => oldWidget.open != open;
}

/// The bodies are provided by their page owners. This shell knows which
/// resolved route to display, not what to fetch or draw inside it.
class DesktopShell extends StatefulWidget {
  const DesktopShell({
    super.key,
    required this.manifest,
    required this.colors,
    required this.icons,
    required this.brandMark,
    required this.body,
    required this.accountName,
    required this.online,
    required this.syncLabel,
    required this.unread,
    required this.notifications,
    required this.onSignOut,
    required this.onSleep,
    required this.loadProjects,
    this.version,
    this.onSearch,
    this.onTheme,
    this.onSyncDetails,
    this.arabic = true,
    this.onLanguage,
    this.initialRoute = '/',
    this.chromeTheme,
    this.mailUnread = 0,
  });

  final NavRail? manifest;
  final ShellColors colors;
  final ShellIconBuilder icons;
  final Widget brandMark;
  final Widget Function(
    BuildContext,
    ShellDestination,
    bool arabic,
    VoidCallback onBack,
  )
  body;
  final String accountName, syncLabel;
  final bool online, arabic;
  final int unread;
  final int mailUnread;
  final List<BellPreview> notifications;
  final String? version;
  final String initialRoute;
  final ThemeData Function(bool arabic)? chromeTheme;
  final VoidCallback onSignOut, onSleep;
  final VoidCallback? onTheme, onLanguage, onSyncDetails;
  final ValueChanged<String>? onSearch;
  final Future<List<ScopedProject>?> Function() loadProjects;

  @override
  State<DesktopShell> createState() => _DesktopShellState();
}

class _DesktopShellState extends State<DesktopShell> {
  late bool arabic = widget.arabic;
  late String route = widget.initialRoute;
  String? selectedId, openGroup, openProjects;
  final _history = <({String route, String? id})>[];
  bool collapsed = false;
  ProjectDisclosureStatus projectStatus = ProjectDisclosureStatus.idle;
  List<ScopedProject> projects = const [];

  @override
  void didUpdateWidget(DesktopShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.arabic != widget.arabic) arabic = widget.arabic;
    if (!identical(oldWidget.manifest, widget.manifest)) {
      final sameIds = oldWidget.manifest?.links.map((e) => e.linkId).toSet();
      final ids = widget.manifest?.links.map((e) => e.linkId).toSet();
      if (ids == null ||
          sameIds == null ||
          !ids.containsAll(sameIds) ||
          !sameIds.containsAll(ids)) {
        openProjects = null;
        projects = const [];
        projectStatus = ProjectDisclosureStatus.idle;
      }
      final current = widget.manifest?.activeLink(
        route,
        selectedId: selectedId,
      );
      if (current == null && route != '/notifications') {
        route =
            widget.manifest?.links.firstOrNull?.route ?? widget.initialRoute;
        selectedId = null;
      }
    }
  }

  void _navigate(NavRow link) => _go(link.route, link.linkId);

  void _navigateStandalone(String path) => _go(path, null);

  void _go(String path, String? id) {
    if (path == route && id == selectedId) return;
    setState(() {
      _history.add((route: route, id: selectedId));
      route = path;
      selectedId = id;
    });
  }

  void _goBack() {
    while (_history.isNotEmpty) {
      final previous = _history.removeLast();
      if (widget.manifest?.activeLink(
                previous.route,
                selectedId: previous.id,
              ) !=
              null ||
          previous.route == '/notifications') {
        setState(() {
          route = previous.route;
          selectedId = previous.id;
        });
        return;
      }
    }
    final landing =
        widget.manifest?.links
            .where((link) => link.route == widget.initialRoute)
            .firstOrNull ??
        widget.manifest?.links.firstOrNull;
    if (landing != null)
      setState(() {
        route = landing.route;
        selectedId = landing.linkId;
      });
  }

  Future<void> _toggleProjects(NavRow link) async {
    if (openProjects == link.linkId) {
      setState(() => openProjects = null);
      return;
    }
    setState(() => openProjects = link.linkId);
    if (projectStatus == ProjectDisclosureStatus.ready ||
        projectStatus == ProjectDisclosureStatus.loading)
      return;
    setState(() => projectStatus = ProjectDisclosureStatus.loading);
    final requested = widget.manifest;
    final list = await widget.loadProjects();
    if (!mounted || !identical(requested, widget.manifest)) {
      if (mounted && projectStatus == ProjectDisclosureStatus.loading) {
        setState(() => projectStatus = ProjectDisclosureStatus.idle);
      }
      return;
    }
    setState(() {
      projects = list ?? const [];
      projectStatus = list == null
          ? ProjectDisclosureStatus.unavailable
          : ProjectDisclosureStatus.ready;
    });
  }

  @override
  Widget build(BuildContext context) {
    final manifest = widget.manifest;
    final colors = widget.colors;
    final theme = widget.chromeTheme?.call(arabic) ?? Theme.of(context);
    final active = manifest?.activeLink(route, selectedId: selectedId);
    final mail = manifest?.links
        .where((link) => link.route == '/communications/mail')
        .firstOrNull;
    final settings = manifest?.settings;
    final home = manifest?.links.where((link) => link.route == '/').firstOrNull;
    return Directionality(
      textDirection: arabic ? TextDirection.rtl : TextDirection.ltr,
      child: DesktopGround(
        child: Column(
        children: [
          Theme(
            data: theme,
            child: DesktopTopBar(
              arabic: arabic,
              icons: widget.icons,
              brandMark: widget.brandMark,
              surface: colors.bar,
              overlay: colors.overlay,
              border: colors.border,
              strong: colors.strong,
              muted: colors.muted,
              accent: colors.accent,
              ok: colors.ok,
              warn: colors.warn,
              badge: colors.badge,
              accountName: widget.accountName,
              online: widget.online,
              syncLabel: widget.syncLabel,
              unread: widget.unread,
              mailUnread: widget.mailUnread,
              notifications: widget.notifications,
              collapsed: collapsed,
              onToggleRail: () => setState(() => collapsed = !collapsed),
              onHome: () {
                if (home != null) _navigate(home);
              },
              onSearch: widget.onSearch,
              onOpenMail: mail == null ? null : () => _navigate(mail),
              onOpenNotifications: () => _navigateStandalone('/notifications'),
              onSyncDetails: widget.onSyncDetails,
              onLanguage:
                  widget.onLanguage ?? () => setState(() => arabic = !arabic),
              onTheme: widget.onTheme,
              onSettings: settings == null ? null : () => _navigate(settings),
              onSleep: widget.onSleep,
              onSignOut: widget.onSignOut,
            ),
          ),
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (manifest != null && manifest.links.isNotEmpty)
                  Theme(
                    data: theme,
                    child: SidebarRail(
                      manifest: manifest,
                      arabic: arabic,
                      icons: widget.icons,
                      surface: colors.surface,
                      border: colors.border,
                      strong: colors.strong,
                      muted: colors.muted,
                      accent: colors.accent,
                      selectedFill: colors.selectedFill,
                      expandedGroups: openGroup == null
                          ? const {}
                          : {openGroup!},
                      onToggleGroup: (code) => setState(() {
                        openGroup = openGroup == code ? null : code;
                      }),
                      onNavigate: _navigate,
                      route: route,
                      selectedLinkId: selectedId,
                      collapsed: collapsed,
                      version: widget.version,
                      onToggleProjects: _toggleProjects,
                      expandedProjectsId: openProjects,
                      projectStatus: projectStatus,
                      projects: projects,
                      onProject: (link, project) =>
                          _go('${link.route}/${project.id}', link.linkId),
                    ),
                  ),
                Expanded(
                  child: ShellNavigator(
                    open: (path) => _go(path, null),
                    child: widget.body(
                      context,
                      (
                        route: route,
                        linkId: active?.linkId,
                        label: active?.title,
                      ),
                      arabic,
                      _goBack,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
        ),
      ),
    );
  }
}
