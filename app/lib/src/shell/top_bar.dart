import 'package:flutter/material.dart';

import '../design/desktop_tokens.dart';
import 'sidebar_rail.dart';

typedef BellPreview = ({String kind, String title, String time});

/// Chrome only. The caller provides real account/sync/notification state and
/// links; visual counts never stand in for fetched data.
class DesktopTopBar extends StatelessWidget {
  const DesktopTopBar({
    super.key,
    required this.arabic,
    required this.icons,
    required this.brandMark,
    required this.surface,
    required this.overlay,
    required this.border,
    required this.strong,
    required this.muted,
    required this.accent,
    required this.ok,
    required this.warn,
    required this.badge,
    required this.accountName,
    required this.online,
    required this.syncLabel,
    required this.unread,
    required this.notifications,
    required this.onToggleRail,
    required this.onHome,
    required this.onSearch,
    required this.onOpenMail,
    required this.onOpenNotifications,
    required this.onSyncDetails,
    required this.onLanguage,
    required this.onSettings,
    required this.onSleep,
    required this.onSignOut,
    this.onTheme,
    this.collapsed = false,
    this.mailUnread = 0,
  });

  final bool arabic, online, collapsed;
  final ShellIconBuilder icons;
  final Widget brandMark;
  final Color surface, overlay, border, strong, muted, accent, ok, warn, badge;
  final String accountName, syncLabel;
  final int unread;

  /// Unread mail in this person's Inbox, from `GET /internal/mail/folders`.
  /// The web puts this count on the same mail icon; the desktop used to draw
  /// the icon with no badge at all.
  final int mailUnread;
  final List<BellPreview> notifications;
  final VoidCallback onToggleRail, onHome, onLanguage, onSleep, onSignOut;
  final VoidCallback? onOpenMail,
      onOpenNotifications,
      onSyncDetails,
      onSettings,
      onTheme;
  final ValueChanged<String>? onSearch;

  String _t(String ar, String en) => arabic ? ar : en;

  @override
  Widget build(BuildContext context) => Material(
    color: surface,
    child: Container(
      // The web's bar is 48 tall with a white 7% rim, not 52 with a grey one.
      height: 48,
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: DesktopTokens.cardRim)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth >= 1080;
          return Row(
            children: [
              _button(
                collapsed ? 'expand-sidebar' : 'collapse-sidebar',
                collapsed
                    ? _t('افتح القائمة', 'Expand navigation')
                    : _t('اطوي القائمة', 'Collapse navigation'),
                onToggleRail,
              ),
              SizedBox(width: wide ? 103 : 12),
              InkWell(
                onTap: onHome,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(width: 34, height: 24, child: brandMark),
                    if (constraints.maxWidth > 620) ...[
                      const SizedBox(width: 10),
                      Text(
                        'G-Empire',
                        textDirection: TextDirection.ltr,
                        style: TextStyle(
                          color: strong,
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (constraints.maxWidth > 650) ...[
                const Spacer(),
                Flexible(
                  flex: 4,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 360),
                    child: SizedBox(
                      height: 32,
                      child: TextField(
                        key: const ValueKey('shell-search'),
                        readOnly: onSearch == null,
                        textInputAction: TextInputAction.search,
                        onSubmitted: onSearch,
                        style: TextStyle(color: strong, fontSize: 14),
                        decoration: InputDecoration(
                          hintText: _t(
                            'البحث في العملاء والمشاريع والمهام والموظفين',
                            'Search clients, projects, tasks and employees',
                          ),
                          hintStyle: TextStyle(
                            color: muted,
                            fontSize: 14,
                            overflow: TextOverflow.ellipsis,
                          ),
                          prefixIcon: Icon(
                            Icons.search,
                            size: 16,
                            color: muted,
                          ),
                          prefixIconConstraints: const BoxConstraints(
                            minWidth: 34,
                          ),
                          contentPadding: const EdgeInsetsDirectional.only(
                            end: 10,
                          ),
                          filled: true,
                          fillColor: overlay,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(18),
                            borderSide: BorderSide(color: border),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(18),
                            borderSide: BorderSide(color: border),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
              const Spacer(),
              if (constraints.maxWidth > 875) ...[
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _dot(online ? ok : warn),
                    const SizedBox(width: 6),
                    Text(
                      online ? _t('متصل', 'Online') : _t('غير متصل', 'Offline'),
                      style: TextStyle(color: muted, fontSize: 11),
                    ),
                  ],
                ),
                const SizedBox(width: 14),
                InkWell(
                  onTap: onSyncDetails,
                  borderRadius: BorderRadius.circular(17),
                  child: Container(
                    height: 34,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(17),
                      border: Border.all(color: border),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _dot(online ? ok : warn),
                        const SizedBox(width: 7),
                        Text(
                          syncLabel,
                          style: TextStyle(color: strong, fontSize: 14),
                        ),
                      ],
                    ),
                  ),
                ),
                _separator(),
              ],
              _mailButton(),
              const SizedBox(width: 4),
              _bell(),
              _separator(),
              _menu('appearance', _t('المظهر', 'Appearance'), [
                if (onTheme != null) _item(_t('المظهر', 'Theme'), onTheme),
                _item(arabic ? 'English' : 'العربية', onLanguage),
              ]),
              _separator(),
              _account(constraints.maxWidth > 560),
            ],
          );
        },
      ),
    ),
  );

  Widget _dot(Color color) => Container(
    width: 8,
    height: 8,
    decoration: BoxDecoration(color: color, shape: BoxShape.circle),
  );

  Widget _separator() =>
      SizedBox(height: 32, child: VerticalDivider(width: 24, color: border));

  Widget _button(String key, String title, VoidCallback? press) => Tooltip(
    message: title,
    child: IconButton(
      key: ValueKey('shell-top-$key'),
      tooltip: null,
      visualDensity: VisualDensity.compact,
      constraints: const BoxConstraints.tightFor(width: 34, height: 34),
      padding: EdgeInsets.zero,
      onPressed: press,
      icon: icons(key, 20, muted),
    ),
  );

  MenuStyle get _popupStyle => MenuStyle(
    backgroundColor: WidgetStatePropertyAll(overlay),
    shape: WidgetStatePropertyAll(
      RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: border),
      ),
    ),
  );

  MenuItemButton _item(String title, VoidCallback? onPressed) =>
      MenuItemButton(onPressed: onPressed, child: Text(title));

  Widget _menu(String icon, String title, List<Widget> entries) => MenuAnchor(
    style: _popupStyle,
    menuChildren: entries,
    builder: (context, menu, _) =>
        _button(icon, title, () => menu.isOpen ? menu.close() : menu.open()),
  );

  Widget _account(bool showName) => MenuAnchor(
    style: _popupStyle,
    menuChildren: [
      if (onSettings != null) _item(_t('الإعدادات', 'Settings'), onSettings),
      _item(_t('اقفل الشاشة', 'Sleep now'), onSleep),
      _item(_t('تسجيل الخروج', 'Sign Out'), onSignOut),
    ],
    builder: (context, menu, _) => InkWell(
      onTap: () => menu.isOpen ? menu.close() : menu.open(),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircleAvatar(
            radius: 14,
            backgroundColor: accent.withValues(alpha: .13),
            foregroundColor: accent,
            child: Text(
              accountName.characters.firstOrNull ?? '?',
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
            ),
          ),
          if (showName) ...[
            const SizedBox(width: 8),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 94),
              child: Text(
                accountName,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: muted, fontSize: 14),
              ),
            ),
            Icon(Icons.arrow_drop_down, size: 16, color: muted),
          ],
        ],
      ),
    ),
  );

  /// The mail icon with its unread count, the same shape the bell uses. The
  /// badge is drawn only when the server actually reported a count: a zero is
  /// drawn as no badge, never as a made-up number.
  Widget _mailButton() => Stack(
    clipBehavior: Clip.none,
    children: [
      _button(
        'mail-box',
        mailUnread > 0
            ? _t('البريد الداخلي · $mailUnread غير مقروء', 'Internal Mail · $mailUnread unread')
            : _t('البريد الداخلي', 'Internal Mail'),
        onOpenMail,
      ),
      if (mailUnread > 0)
        PositionedDirectional(
          end: -1,
          top: -5,
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: badge,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: surface, width: 1.5),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                child: Text(
                  mailUnread > 99 ? '99+' : '$mailUnread',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
          ),
        ),
    ],
  );

  Widget _bell() => MenuAnchor(
    style: _popupStyle,
    menuChildren: [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        child: SizedBox(
          width: 284,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                _t('الإشعارات', 'Notifications'),
                style: TextStyle(
                  color: accent,
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
              ),
              if (notifications.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Text(
                    _t('مفيش إشعارات دلوقتي.', 'No notifications right now.'),
                    style: TextStyle(color: muted, fontSize: 13),
                  ),
                ),
              for (final item in notifications.take(5)) ...[
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 9),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      DecoratedBox(
                        decoration: BoxDecoration(
                          color: surface,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          child: Text(
                            item.kind,
                            style: TextStyle(
                              color: muted,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        item.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: strong,
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        item.time,
                        style: TextStyle(color: muted, fontSize: 11),
                      ),
                    ],
                  ),
                ),
                Divider(height: 1, color: border),
              ],
              if (onOpenNotifications != null)
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton(
                    onPressed: onOpenNotifications,
                    child: Text(
                      _t('اطلع على كل الإشعارات', 'Show all notifications'),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    ],
    builder: (context, menu, _) => Stack(
      clipBehavior: Clip.none,
      children: [
        _button(
          'bell',
          _t('الإشعارات', 'Notifications'),
          () => menu.isOpen ? menu.close() : menu.open(),
        ),
        if (unread > 0)
          PositionedDirectional(
            end: -1,
            top: -5,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: badge,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: surface, width: 1.5),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 5,
                    vertical: 1,
                  ),
                  child: Text(
                    '$unread',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );
}
