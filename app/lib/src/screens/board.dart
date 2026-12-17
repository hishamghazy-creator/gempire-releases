import 'package:flutter/material.dart';
import 'package:gempire_sync/gempire_sync.dart';

import '../app_state.dart';
import '../strings.dart';
import '../theme.dart';
import '../widgets/status_banner.dart';
import '../widgets/task_editor.dart';
import 'task_card.dart';
import '../widgets/leave_request.dart';

/// The board: one column per stage of the work this person can see, one card
/// per task. Everything on it comes from the local mirror, so it opens and
/// works with no network; a card edited offline shows "saved here · waiting"
/// until the queue drains.
/// Statuses the board does not draw. The web's board endpoint excludes exactly
/// these two, and the two clients disagreeing about what is on the board is the
/// first thing a person notices.
const Set<String> boardHiddenStatuses = {'Cancelled', 'Completed'};

class BoardScreen extends StatelessWidget {
  const BoardScreen({super.key, required this.app});
  final AppState app;

  @override
  Widget build(BuildContext context) {
    final stages = app.stages;
    final byStage = <int, List<TaskRow>>{};
    for (final task in app.tasks) {
      // The same rule the web's board list applies: a cancelled or completed
      // task is not a card. They stay in the local file - another screen may
      // legitimately open one by id - but the board is what is being worked on.
      if (boardHiddenStatuses.contains(task.status)) continue;
      byStage.putIfAbsent(task.stageId ?? -1, () => []).add(task);
    }
    // A task whose stage the server did not return still has to be visible:
    // it goes into a last column rather than disappearing.
    final orphans = byStage[-1] ?? const <TaskRow>[];

    return AnimatedBuilder(
      animation: app,
      builder: (context, _) => Scaffold(
        appBar: AppBar(
          title: Row(
            children: [
              const Text(Ar.workStation, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
              const SizedBox(width: 14),
              _Pill(
                text: app.online ? Ar.online : Ar.offline,
                color: app.online ? ErpTheme.green : ErpTheme.red,
              ),
              const SizedBox(width: 8),
              if (app.queued > 0) _Pill(text: '${app.queued} ${Ar.queued}', color: ErpTheme.amber),
            ],
          ),
          actions: [
            IconButton(
              tooltip: Ar.requestLeave,
              onPressed: () => showDialog<void>(
                context: context,
                builder: (_) => Dialog(
                  backgroundColor: ErpTheme.card,
                  child: SizedBox(
                    width: 720,
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: LeaveRequestPanel(app: app),
                    ),
                  ),
                ),
              ),
              icon: const Icon(Icons.event_busy_outlined, size: 19),
            ),
            IconButton(
              tooltip: Ar.listView,
              onPressed: () => app.showList(),
              icon: const Icon(Icons.view_list_outlined, size: 19),
            ),
            IconButton(
              tooltip: Ar.syncNow,
              onPressed: app.busy ? null : () => app.syncNow(),
              icon: app.busy
                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.sync, size: 19),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Center(
                child: Text(app.userName, style: const TextStyle(color: ErpTheme.dim, fontSize: 12.5)),
              ),
            ),
            PopupMenuButton<String>(
              onSelected: (value) {
                if (value == 'signout') app.signOut();
              },
              itemBuilder: (_) => const [PopupMenuItem(value: 'signout', child: Text(Ar.signOut))],
            ),
          ],
        ),
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (app.error != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 0),
                child: StatusBanner(text: arAppMessage(app.error)),
              ),
            Expanded(
              child: RefreshIndicator(
                onRefresh: app.syncNow,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.fromLTRB(18, 14, 18, 18),
                  children: [
                    for (final stage in stages)
                      _Column(
                        number: stage.number,
                        title: stage.name,
                        subtitle: arStatus(stage.status),
                        tasks: byStage[stage.stageId] ?? const [],
                        app: app,
                      ),
                    if (orphans.isNotEmpty)
                      _Column(title: Ar.noStage, subtitle: Ar.stageMissing, tasks: orphans, app: app),
                    if (stages.isEmpty && app.tasks.isEmpty)
                      const Padding(
                        padding: EdgeInsets.all(40),
                        child: Center(child: Text(Ar.nothingOnBoard, style: TextStyle(color: ErpTheme.dim))),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Column extends StatelessWidget {
  const _Column({required this.title, required this.tasks, required this.app, this.subtitle, this.number});
  final String title;
  final String? subtitle;
  final int? number;
  final List<TaskRow> tasks;
  final AppState app;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 286,
      margin: const EdgeInsetsDirectional.only(start: 12),
      decoration: BoxDecoration(
        color: const Color(0xFF121215),
        border: Border.all(color: ErpTheme.line),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
            child: Row(
              children: [
                // The stage number stands on its own, so "1" and an Arabic
                // name never end up reordered into each other.
                if (number != null)
                  Container(
                    margin: const EdgeInsetsDirectional.only(end: 8),
                    width: 22,
                    height: 22,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: ErpTheme.gold.withValues(alpha: 0.12),
                      border: Border.all(color: ErpTheme.gold.withValues(alpha: 0.4)),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text('$number', style: const TextStyle(color: ErpTheme.gold, fontSize: 11.5)),
                  ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                      if (subtitle != null && subtitle!.isNotEmpty)
                        Text(subtitle!, style: const TextStyle(color: ErpTheme.dim, fontSize: 11)),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                    border: Border.all(color: ErpTheme.line),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text('${tasks.length}', style: const TextStyle(color: ErpTheme.dim, fontSize: 11)),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
              children: [for (final task in tasks) _Card(task: task, app: app)],
            ),
          ),
        ],
      ),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.task, required this.app});
  final TaskRow task;
  final AppState app;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(11, 9, 9, 9),
      decoration: BoxDecoration(
        color: ErpTheme.card,
        border: Border.all(
          color: task.syncState == 'synced' ? ErpTheme.line : ErpTheme.amber.withValues(alpha: 0.5),
        ),
        borderRadius: BorderRadius.circular(9),
      ),
      child: InkWell(
        onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (_) => TaskCardScreen(app: app, task: task),
        )),
        child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(task.title ?? '', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
          if ((task.description ?? '').isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                task.description!,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: ErpTheme.dim, fontSize: 11.5),
              ),
            ),
          const SizedBox(height: 7),
          Row(
            children: [
              Text('#${task.taskId}', style: const TextStyle(color: ErpTheme.dim, fontSize: 11)),
              const Spacer(),
              if (app.unsavedWrites.any((w) => w.entityId == '${task.taskId}'))
                const SyncBadge('rejected', label: Ar.notSavedHere)
              else
                SyncBadge(task.syncState),
              const SizedBox(width: 4),
              InkWell(
                onTap: () => showTaskEditor(context, app, task),
                child: const Padding(
                  padding: EdgeInsets.all(3),
                  child: Icon(Icons.edit_outlined, size: 15, color: ErpTheme.dim),
                ),
              ),
            ],
          ),
        ],
        ),
      ),
    );
  }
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
