import 'dart:async';

import 'package:flutter/material.dart';

import '../app_state.dart';
import '../screens/attendance.dart';
import '../screens/board.dart';
import '../screens/notifications.dart';
import '../strings.dart';
import 'desktop_shell.dart';
import 'scoped_projects.dart';
import 'workspace_chrome.dart';

/// Only registered pages get a body. The manifest, not this registration
/// point, decides the title, link, visible group and access for each account.
class DesktopWorkspace extends StatefulWidget {
  const DesktopWorkspace({super.key, required this.app});
  final AppState app;

  @override
  State<DesktopWorkspace> createState() => _DesktopWorkspaceState();
}

class _DesktopWorkspaceState extends State<DesktopWorkspace> {
  bool _arabic = true;
  AppState get app => widget.app;

  @override
  void initState() {
    super.initState();
    unawaited(app.refreshWebRailVersion());
  }

  @override
  Widget build(BuildContext context) => DesktopShell(
    manifest: app.navRail,
    arabic: _arabic,
    onLanguage: () => setState(() => _arabic = !_arabic),
    chromeTheme: workspaceTheme,
    colors: workspaceColors,
    icons: workspaceIcon,
    brandMark: workspaceBrand(),
    body: _body,
    initialRoute: '/production-board',
    accountName: app.userName,
    online: app.online,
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
              (_arabic ? Ar.notifications : 'Notification'),
          time: _arabic ? arDate(n.createdAt) : n.createdAt,
        ),
    ],
    onSignOut: () => unawaited(_confirmSignOut(context)),
    onSleep: app.lockNow,
    onSyncDetails: () => unawaited(_syncDetails(context)),
    loadProjects: () => readScopedProjects(app.pageApi),
    version: app.webRailVersion,
  );

  String get _syncLabel {
    if (app.queued > 0)
      return _arabic
          ? '${app.queued} ${Ar.queued}'
          : '${app.queued} waiting to sync';
    if (app.lastSync == null)
      return _arabic ? 'المزامنة لسه ما تمتّش' : 'Not synced yet';
    return _arabic ? 'تمت مزامنة كل التغييرات' : 'All changes synced';
  }

  Widget _body(
    BuildContext context,
    ShellDestination destination,
    bool arabic,
    VoidCallback onBack,
  ) {
    final allowed =
        destination.linkId != null || destination.route == '/notifications';
    if (allowed) {
      switch (destination.route) {
        case '/production-board':
          return BoardScreen(app: app, showLegacyAppBar: false);
        case '/attendance':
          return AttendanceScreen(app: app, onBack: onBack);
        case '/notifications':
          return NotificationsScreen(app: app, onBack: onBack);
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
        title: Text(_arabic ? Ar.signOutTitle : 'Sign out?'),
        content: Text(
          _arabic
              ? app.queued > 0
                    ? '${Ar.signOutWithQueue}\n${app.queued} ${Ar.queued}'
                    : Ar.signOutNoQueue
              : 'Any work waiting to sync stays on this device.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(_arabic ? Ar.stay : 'Stay'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(_arabic ? Ar.signOutAnyway : 'Sign out'),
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
          child: Text(_arabic ? Ar.syncNow : 'Sync now'),
        ),
      ],
    ),
  );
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
