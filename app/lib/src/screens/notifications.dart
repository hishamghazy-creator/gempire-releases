import 'package:flutter/material.dart';

import 'package:gempire_sync/gempire_sync.dart';

import '../app_state.dart';
import '../design/desktop_tokens.dart';
import '../rail_titles.dart';
import '../shell/desktop_shell.dart';
import '../strings.dart';
import 'offline/offline_notice.dart';
import '../theme.dart';

/// What the server told this person about their own work, newest first, said
/// in Arabic by the server's stable trigger type. Marking one read changes the
/// row at once and queues the write, so it works with no line and replays
/// harmlessly.
///
/// The web's own notifications page (`/notifications`) also has a search box, a
/// read filter, a per-type count and a link from a row to the task it is about.
/// This screen draws the same four over the same rows, so the two surfaces do
/// not disagree about what a person can do with a notification.
class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key, required this.app, this.onBack});

  final AppState app;
  final VoidCallback? onBack;

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  final _search = TextEditingController();
  String _query = '';
  String _readFilter = '';

  bool get _arabic => Directionality.of(context) == TextDirection.rtl;
  String _t(String ar, String en) => _arabic ? ar : en;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  /// The server's trigger type in Arabic. An unknown type falls back to a plain
  /// word rather than leaking its snake_case key into the interface.
  String _label(String triggerType) {
    final arabic = arTrigger(triggerType);
    return arabic.contains('_') ? _t('إشعار', 'Notification') : arabic;
  }

  String _title(NotificationRow row) =>
      widget.app.taskById(row.relatedTaskId ?? -1)?.title ?? '';

  List<NotificationRow> get _visible {
    final query = _query.trim().toLowerCase();
    return [
      for (final row in widget.app.notifications)
        if ((_readFilter.isEmpty ||
                (_readFilter == 'unread' ? row.unread : !row.unread)) &&
            (query.isEmpty ||
                _label(row.triggerType).toLowerCase().contains(query) ||
                _title(row).toLowerCase().contains(query)))
          row,
    ];
  }

  @override
  Widget build(BuildContext context) {
    final app = widget.app;
    final rows = _visible;
    final unreadVisible = rows.where((row) => row.unread).length;
    return Scaffold(
      backgroundColor: ErpTheme.bg,
      appBar: AppBar(
        title: Row(
          children: [
            Text(
              railTitle(app, RailRoutes.notifications, Ar.notifications),
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
            ),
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
                  '${app.unreadNotifications} ${En.tr(Ar.unread, En.unread)}',
                  style: const TextStyle(color: ErpTheme.amber, fontSize: 11.5),
                ),
              ),
          ],
        ),
        actions: [
          if (app.unreadNotifications > 0)
            TextButton(
              onPressed: () {
                for (final n in app.notifications.where((n) => n.unread).toList()) {
                  app.markNotificationRead(n.notificationId);
                }
              },
              child: Text(En.tr(Ar.markAllRead, En.markAllRead)),
            ),
          IconButton(
            tooltip: En.tr(Ar.backToList, En.backToList),
            onPressed: widget.onBack ?? app.showList,
            icon: const Icon(Icons.arrow_back, size: 19),
          ),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 14, 22, 8),
            child: Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 40,
                    child: TextField(
                      controller: _search,
                      onChanged: (value) => setState(() => _query = value),
                      style: (Theme.of(context).textTheme.bodyMedium ?? const TextStyle())
                          .copyWith(color: ErpTheme.text, fontSize: 13),
                      decoration: InputDecoration(
                        isDense: true,
                        filled: true,
                        fillColor: const Color(0xFF101013),
                        hintText: _t('دوّر في الرسائل أو النوع', 'Search messages or type'),
                        hintStyle: const TextStyle(color: ErpTheme.dim, fontSize: 12.5),
                        prefixIcon: const Icon(Icons.search, size: 17, color: ErpTheme.dim),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(9),
                          borderSide: const BorderSide(color: ErpTheme.line),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(9),
                          borderSide: const BorderSide(color: ErpTheme.line),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(9),
                          borderSide: const BorderSide(color: ErpTheme.gold),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: _readFilter,
                    dropdownColor: ErpTheme.card,
                    style: (Theme.of(context).textTheme.bodyMedium ?? const TextStyle())
                        .copyWith(color: ErpTheme.text, fontSize: 12.5),
                    items: [
                      DropdownMenuItem(value: '', child: Text(_t('كل الإشعارات', 'All notifications'))),
                      DropdownMenuItem(value: 'unread', child: Text(_t('غير المقروء بس', 'Unread only'))),
                      DropdownMenuItem(value: 'read', child: Text(_t('المقروء بس', 'Read only'))),
                    ],
                    onChanged: (value) => setState(() => _readFilter = value ?? ''),
                  ),
                ),
              ],
            ),
          ),
          if (unreadVisible > 0)
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 8, 22, 0),
              child: Row(
                children: [
                  Text(
                    _t('$unreadVisible غير مقروء على الشاشة', '$unreadVisible unread on screen'),
                    style: const TextStyle(color: ErpTheme.dim, fontSize: 11.5),
                  ),
                  const SizedBox(width: 10),
                  TextButton(
                    onPressed: () {
                      for (final row in rows.where((row) => row.unread).toList()) {
                        app.markNotificationRead(row.notificationId);
                      }
                    },
                    child: Text(_t('تعليم الكل كمقروء', 'Mark all read'), style: const TextStyle(fontSize: 11.5)),
                  ),
                ],
              ),
            ),
          Expanded(
            child: rows.isEmpty
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          _t('مفيش حاجة', 'Nothing here'),
                          style: const TextStyle(
                            color: ErpTheme.gold,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          // Notifications are a type this PC carries, so an
                          // empty stream with no line means nothing has been
                          // saved here yet, not that there is nothing to do.
                          OfflineScope.isOffline(context) &&
                                  app.notifications.isEmpty
                              ? _t(
                                  'مفيش إشعارات محفوظة على الجهاز لسه. أول مزامنة هتجيبها.',
                                  'No notifications are saved on this machine yet. The first sync will bring them.',
                                )
                              : app.notifications.isEmpty
                              ? Ar.noNotifications
                              : _t('مفيش إشعار مطابق للفلتر', 'No notification matches the filter'),
                          style: const TextStyle(color: ErpTheme.text, fontSize: 15, fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          _t(
                            'أي مهمة أو خطوة محتاجة منك هتظهر هنا.',
                            'A task or a step that needs you appears here.',
                          ),
                          style: const TextStyle(color: ErpTheme.dim, fontSize: 12),
                        ),
                      ],
                    ),
                  )
                : ListView(
                    padding: const EdgeInsets.fromLTRB(22, 12, 22, 28),
                    children: [for (final n in rows) _tile(n)],
                  ),
          ),
        ],
      ),
    );
  }

  Widget _tile(NotificationRow row) {
    final app = widget.app;
    final task = row.relatedTaskId == null ? null : app.taskById(row.relatedTaskId!);
    final unread = row.unread;
    final shell = ShellNavigator.maybeOf(context);
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: ErpTheme.card,
        border: Border.all(color: unread ? ErpTheme.amber.withValues(alpha: 0.45) : ErpTheme.line),
        borderRadius: BorderRadius.circular(DesktopTokens.radiusSmall),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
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
                    Text(
                      _label(row.triggerType),
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: unread ? FontWeight.w700 : FontWeight.w400,
                      ),
                    ),
                    if (task != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        task.title ?? '',
                        style: const TextStyle(color: ErpTheme.dim, fontSize: 12),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Text(arDate(row.createdAt), style: const TextStyle(color: ErpTheme.dim, fontSize: 11.5)),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              if (unread)
                TextButton(
                  style: TextButton.styleFrom(
                    minimumSize: const Size(0, 30),
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  onPressed: () => app.markNotificationRead(row.notificationId),
                  child: Text(En.tr(Ar.markRead, En.markRead)),
                )
              else
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Text(
                    row.readAt == null ? Ar.notifications : '${_t('مقروء', 'Read')} · ${arDate(row.readAt)}',
                    style: const TextStyle(color: ErpTheme.dim, fontSize: 11),
                  ),
                ),
              if (row.relatedEscalationId != null) ...[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    border: Border.all(color: ErpTheme.line),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    '${_t('رقم التصعيد', 'Escalation #')} \u2066${row.relatedEscalationId}\u2069',
                    style: const TextStyle(color: ErpTheme.dim, fontSize: 11),
                  ),
                ),
              ],
              if (task != null) ...[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    border: Border.all(color: ErpTheme.line),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    '${_t('رقم المهمة', 'Task #')} \u2066${task.taskId}\u2069',
                    style: const TextStyle(color: ErpTheme.dim, fontSize: 11),
                  ),
                ),
                const SizedBox(width: 6),
                if (shell != null)
                  TextButton(
                    style: TextButton.styleFrom(
                      minimumSize: const Size(0, 30),
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    onPressed: () => shell.open('/production-board'),
                    child: Text(
                      _t('فتح المهمة', 'Open the task'),
                      style: const TextStyle(fontSize: 11.5),
                    ),
                  ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
