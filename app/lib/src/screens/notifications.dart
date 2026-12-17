import 'package:flutter/material.dart';

import 'package:gempire_sync/gempire_sync.dart';

import '../app_state.dart';
import '../rail_titles.dart';
import '../strings.dart';
import '../theme.dart';

/// What the server told this person about their own work, newest first, said
/// in Arabic by the server's stable trigger type. Marking one read changes the
/// row at once and queues the write, so it works with no line and replays
/// harmlessly.
class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key, required this.app, this.onBack});
  final AppState app;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final rows = app.notifications;
    return Scaffold(
      backgroundColor: ErpTheme.bg,
      appBar: AppBar(
        title: Row(
          children: [
            Text(railTitle(app, RailRoutes.notifications, Ar.notifications),
                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
            const SizedBox(width: 12),
            if (app.unreadNotifications > 0)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
                decoration: BoxDecoration(
                  color: ErpTheme.amber.withValues(alpha: 0.16),
                  border: Border.all(color: ErpTheme.amber.withValues(alpha: 0.5)),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  '${app.unreadNotifications} ${Ar.unread}',
                  style: const TextStyle(color: ErpTheme.amber, fontSize: 11.5),
                ),
              ),
          ],
        ),
        actions: [
          if (app.unreadNotifications > 0)
            TextButton(
              onPressed: () {
                for (final n in rows.where((n) => n.unread).toList()) {
                  app.markNotificationRead(n.notificationId);
                }
              },
              child: const Text(Ar.markAllRead),
            ),
          IconButton(
            tooltip: Ar.backToList,
            onPressed: onBack ?? app.showList,
            icon: const Icon(Icons.arrow_back, size: 19),
          ),
        ],
      ),
      body: rows.isEmpty
          ? const Center(child: Text(Ar.noNotifications, style: TextStyle(color: ErpTheme.dim)))
          : ListView(
              padding: const EdgeInsets.fromLTRB(22, 14, 22, 28),
              children: [for (final n in rows) _NotificationTile(app: app, row: n)],
            ),
    );
  }
}

class _NotificationTile extends StatelessWidget {
  const _NotificationTile({required this.app, required this.row});
  final AppState app;
  final NotificationRow row;

  @override
  Widget build(BuildContext context) {
    final taskTitle = row.relatedTaskId == null ? null : app.taskById(row.relatedTaskId!)?.title;
    final when = arDate(row.createdAt);
    final unread = row.unread;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: ErpTheme.card,
        border: Border.all(color: unread ? ErpTheme.amber.withValues(alpha: 0.45) : ErpTheme.line),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            margin: const EdgeInsets.only(top: 5),
            width: 7,
            height: 7,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: unread ? ErpTheme.amber : ErpTheme.line,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(arTrigger(row.triggerType),
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: unread ? FontWeight.w600 : FontWeight.w400,
                    )),
                if (taskTitle != null) ...[
                  const SizedBox(height: 2),
                  Text(taskTitle, style: const TextStyle(color: ErpTheme.dim, fontSize: 12)),
                ],
              ],
            ),
          ),
          const SizedBox(width: 10),
          Text(when, style: const TextStyle(color: ErpTheme.dim, fontSize: 11.5)),
          if (unread) ...[
            const SizedBox(width: 10),
            TextButton(
              onPressed: () => app.markNotificationRead(row.notificationId),
              child: const Text(Ar.markRead),
            ),
          ],
        ],
      ),
    );
  }
}
