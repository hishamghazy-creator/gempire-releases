import 'package:flutter/material.dart';
import 'package:gempire_sync/gempire_sync.dart';

import '../app_state.dart';
import '../rail_titles.dart';
import '../strings.dart';
import '../theme.dart';
import '../widgets/status_banner.dart';
import '../widgets/task_editor.dart';

class WorkStationScreen extends StatelessWidget {
  const WorkStationScreen({super.key, required this.app, this.today});

  final AppState app;

  /// The day the week is grouped around. Null means today, which is what the
  /// app uses; a test passes a fixed day, because a golden taken against the
  /// wall clock is a picture of the day the test happened to run and turns red
  /// by itself the next morning.
  final DateTime? today;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: app,
      builder: (context, _) {
        return Scaffold(
          appBar: AppBar(
            title: Row(
              children: [
                Text(railTitle(app, RailRoutes.productionBoard, En.tr(Ar.workStation, En.workStation)),
                    style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
                const SizedBox(width: 16),
                _Pill(
                  text: app.online ? En.tr(Ar.online, En.online) : En.tr(Ar.offline, En.offline),
                  color: app.online ? ErpTheme.green : ErpTheme.red,
                ),
                const SizedBox(width: 8),
                if (app.queued > 0) _Pill(text: '${app.queued} ${Ar.queued}', color: ErpTheme.amber),
                const SizedBox(width: 8),
                if (app.lastSync != null)
                  _Pill(text: '${Ar.lastSync} ${arTime(app.lastSync!)}', color: ErpTheme.dim),
              ],
            ),
            actions: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Center(child: Text(app.userName, style: const TextStyle(color: ErpTheme.dim, fontSize: 12.5))),
              ),
              IconButton(
                tooltip: En.tr(Ar.attendance, En.attendance),
                onPressed: app.showAttendance,
                icon: const Icon(Icons.fingerprint, size: 19),
              ),
              IconButton(
                tooltip: Ar.notifications,
                onPressed: app.showNotifications,
                icon: Badge(
                  isLabelVisible: app.unreadNotifications > 0,
                  label: Text('${app.unreadNotifications}'),
                  child: const Icon(Icons.notifications_none, size: 19),
                ),
              ),
              IconButton(
                tooltip: En.tr(Ar.boardView, En.boardView),
                onPressed: app.showBoard,
                icon: const Icon(Icons.view_kanban_outlined, size: 19),
              ),
              IconButton(
                tooltip: Ar.syncNow,
                onPressed: app.busy ? null : () => app.syncNow(),
                icon: app.busy
                    ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.sync, size: 19),
              ),
              PopupMenuButton<String>(
                tooltip: En.tr(Ar.accountMenu, En.accountMenu),
                onSelected: (value) {
                  if (value == 'signout') _signOut(context, app);
                },
                itemBuilder: (_) => [
                  PopupMenuItem<String>(
                    enabled: false,
                    child: Text(app.userName, style: const TextStyle(color: ErpTheme.dim, fontSize: 12.5)),
                  ),
                  const PopupMenuDivider(),
                  const PopupMenuItem(value: 'signout', child: Text(Ar.signOut)),
                ],
              ),
            ],
          ),
          body: RefreshIndicator(
            onRefresh: app.syncNow,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(22, 14, 22, 28),
              children: [
                if (app.error != null)
                  StatusBanner(text: arAppMessage(app.error)),
                if (app.tasks.isEmpty)
                  Padding(
                    padding: EdgeInsets.symmetric(vertical: 40),
                    child: Center(
                      child: Text(En.tr(Ar.nothingAssigned, En.nothingAssigned), style: TextStyle(color: ErpTheme.dim)),
                    ),
                  ),
                for (final group in _grouped(app.tasks, today: today)) ...[
                  Padding(
                    padding: const EdgeInsets.only(top: 8, bottom: 8),
                    // Late is the one heading that has to be seen from across
                    // the room: red like the other states that need attention,
                    // not the dim grey of "today" and "this week", which are
                    // only places on a calendar.
                    child: Text(group.key,
                        style: TextStyle(
                          color: group.key == En.tr(Ar.overdue, En.overdue) ? ErpTheme.red : ErpTheme.dim,
                          fontSize: 11.5,
                          fontWeight: group.key == En.tr(Ar.overdue, En.overdue)
                              ? FontWeight.w700
                              : FontWeight.w400,
                        )),
                  ),
                  for (final task in group.value) _TaskTile(app: app, task: task),
                ],
                if (app.refused.isNotEmpty) ...[
                  const SizedBox(height: 26),
                  Text(En.tr(Ar.notSavedNoLongerYours, En.notSavedNoLongerYours),
                      style: TextStyle(color: ErpTheme.red, fontSize: 12, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 8),
                  for (final row in app.refused) _RefusedTile(row: row),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

/// My Work: what is due first, grouped the way a person thinks about a week.
List<MapEntry<String, List<TaskRow>>> _grouped(List<TaskRow> tasks, {DateTime? today}) {
  final now = today ?? DateTime.now();
  DateTime? day(DateTime? d) => d == null ? null : DateTime(d.year, d.month, d.day);
  final startOfToday = DateTime(now.year, now.month, now.day);
  final groups = <String, List<TaskRow>>{};
  String bucket(TaskRow t) {
    final due = day(DateTime.tryParse(t.dueDate ?? ''));
    if (due == null) return En.tr(Ar.noDate, En.noDate);
    final diff = due.difference(startOfToday).inDays;
    if (diff < 0) return En.tr(Ar.overdue, En.overdue);
    if (diff == 0) return En.tr(Ar.today, En.today);
    if (diff <= 7) return En.tr(Ar.thisWeek, En.thisWeek);
    return En.tr(Ar.later, En.later);
  }

  for (final task in tasks) {
    groups.putIfAbsent(bucket(task), () => []).add(task);
  }
  final order = [En.tr(Ar.overdue, En.overdue), En.tr(Ar.today, En.today), En.tr(Ar.thisWeek, En.thisWeek), En.tr(Ar.later, En.later), En.tr(Ar.noDate, En.noDate)];
  for (final list in groups.values) {
    list.sort((a, b) => (a.dueDate ?? '9999').compareTo(b.dueDate ?? '9999'));
  }
  return [
    for (final key in order)
      if (groups.containsKey(key)) MapEntry(key, groups[key]!),
  ];
}

class _Pill extends StatelessWidget {
  const _Pill({required this.text, required this.color});
  final String text;
  final Color color;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
        decoration: BoxDecoration(
          border: Border.all(color: color.withValues(alpha: 0.5)),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(text, style: TextStyle(color: color, fontSize: 11.5)),
      );
}

class _TaskTile extends StatelessWidget {
  const _TaskTile({required this.app, required this.task});
  final AppState app;
  final TaskRow task;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
      decoration: BoxDecoration(
        color: ErpTheme.card,
        border: Border.all(color: ErpTheme.line),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 46,
            child: Text('#${task.taskId}', style: const TextStyle(color: ErpTheme.dim, fontSize: 12)),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(task.title ?? '', style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600)),
                if ((task.description ?? '').isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(task.description!, style: const TextStyle(color: ErpTheme.dim, fontSize: 12.5)),
                  ),
                if (task.syncNote != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(arSyncNote(task.syncNote), style: const TextStyle(color: ErpTheme.red, fontSize: 12)),
                  ),
              ],
            ),
          ),
          if ((task.dueDate ?? '').isNotEmpty)
            Padding(
              padding: const EdgeInsetsDirectional.only(start: 10),
              child: Text('${En.tr(Ar.due, En.due)} ${arDate(task.dueDate)}', style: const TextStyle(color: ErpTheme.dim, fontSize: 11.5)),
            ),
          const SizedBox(width: 12),
          Text(arStatus(task.status), style: const TextStyle(color: ErpTheme.text, fontSize: 12.5)),
          const SizedBox(width: 12),
          // Words this PC could not keep are not "synced" by any reading.
          if (app.unsavedWrites.any((w) => w.entityId == '${task.taskId}'))
            SyncBadge('rejected', label: En.tr(Ar.notSavedHere, En.notSavedHere))
          else
            SyncBadge(task.syncState),
          IconButton(
            tooltip: En.tr(Ar.edit, En.edit),
            onPressed: () => showTaskEditor(context, app, task),
            icon: const Icon(Icons.edit_outlined, size: 17, color: ErpTheme.dim),
          ),
        ],
      ),
    );
  }

}

/// Signing out on a shared PC keeps the queue, so the person is told that
/// rather than discovering it. The outbox is theirs; it is not thrown away.
/// Signing out always asks first.
///
/// It used to sign straight out when nothing was queued, and the menu that
/// called it held that one item - so a single tap on a three-dot button ended
/// the session with no question and no undo. A menu must never do that: the
/// question is cheap, and being signed out by accident is not.
Future<void> _signOut(BuildContext context, AppState app) async {
  final go = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text(Ar.signOutTitle),
      content: Text(app.queued > 0
          ? '${Ar.signOutWithQueue}\n${app.queued} ${Ar.queued}'
          : Ar.signOutNoQueue),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text(Ar.stay)),
        FilledButton(onPressed: () => Navigator.of(context).pop(true), child: const Text(Ar.signOutAnyway)),
      ],
    ),
  );
  if (go == true) await app.signOut();
}

class _RefusedTile extends StatelessWidget {
  const _RefusedTile({required this.row});
  final RefusedRow row;

  @override
  Widget build(BuildContext context) {
    final own = row.ownChanges.entries.map((e) => '${arFieldName(e.key)}: ${e.value}').join(' · ');
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        border: Border.all(color: ErpTheme.red.withValues(alpha: 0.45)),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('#${row.entityId}  ${En.tr(Ar.yourText, En.yourText)} — $own', style: const TextStyle(fontSize: 13)),
          const SizedBox(height: 3),
          Text(
            arServerError(code: row.serverCode, values: row.serverValues, fallback: row.serverSays),
            style: const TextStyle(color: ErpTheme.red, fontSize: 12),
          ),
          const SizedBox(height: 2),
          Text(En.tr(Ar.noLongerShared, En.noLongerShared), style: TextStyle(color: ErpTheme.dim, fontSize: 11.5)),
        ],
      ),
    );
  }
}
