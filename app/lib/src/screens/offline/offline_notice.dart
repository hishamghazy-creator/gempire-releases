// Keep the same Material import as the app until its dependency migrates.
// ignore_for_file: deprecated_member_use

/// The amber strip that says there is no line, and the panel a screen draws in
/// place of an empty table.
///
/// One widget for every screen, so "offline" looks the same everywhere: the
/// same amber, the same wifi-off glyph, the same full width and the same
/// border. The words come from [OfflineCopy], never from the page, so a screen
/// cannot invent a different story about the same missing connection.
library;

import 'package:flutter/material.dart';

import '../../design/desktop_tokens.dart';
import 'offline_copy.dart';

/// Whether the screen underneath can reach the server, for the pages that
/// draw their own empty state.
///
/// The shell puts this around every page body, so a page never has to be told
/// about the line through its constructor and a page pumped on its own in a
/// test is online by default (nothing in it claims otherwise).
class OfflineScope extends InheritedWidget {
  const OfflineScope({
    super.key,
    required this.online,
    this.lastSync,
    required super.child,
  });

  final bool online;

  /// The engine's stamp for the copy saved on this machine, or null when it
  /// has never synced.
  final DateTime? lastSync;

  /// No scope above a widget means no reason to say it is offline: a page on
  /// its own is not missing a connection, it is just a page.
  static bool isOnline(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<OfflineScope>()?.online ??
      true;

  static bool isOffline(BuildContext context) => !isOnline(context);

  static DateTime? lastSyncOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<OfflineScope>()?.lastSync;

  @override
  bool updateShouldNotify(OfflineScope oldWidget) =>
      oldWidget.online != online || oldWidget.lastSync != lastSync;
}

/// A full-width amber notice. Placed above the page body by the shell, so it
/// is on every screen at once and cannot be forgotten by a new page.
class OfflineNotice extends StatelessWidget {
  const OfflineNotice({
    super.key,
    required this.arabic,
    required this.body,
    this.title,
    this.footnote,
    this.margin = const EdgeInsets.fromLTRB(
      DesktopTokens.space20,
      DesktopTokens.space12,
      DesktopTokens.space20,
      0,
    ),
  });

  /// The route's own class, so the sentence matches what the screen can hold.
  /// The strip for a route, chosen from the data the route can actually show.
  ///
  /// A carried type is not the same thing as a copy on this machine: a route
  /// whose type is carried but whose page has no stored rows must say nothing
  /// is saved yet, not "this is your saved copy". [hasSavedRows] is the page's
  /// own answer; until a page reports one, the honest default is that nothing
  /// is saved, because a sentence claiming a copy that is not there is exactly
  /// the contradiction this round removes.
  factory OfflineNotice.forRoute({
    Key? key,
    required String route,
    required bool arabic,
    DateTime? lastSync,
    bool hasSavedRows = false,
  }) {
    final kind = offlineClassOf(route);
    final saved = kind == OfflineClass.carried && hasSavedRows;
    return OfflineNotice(
      key: key,
      arabic: arabic,
      body: kind == OfflineClass.carried && !hasSavedRows
          ? OfflineCopy.nothingSavedYet(arabic)
          : OfflineCopy.strip(kind, arabic),
      // A freshness line only means something when there is a copy here to be
      // fresh.
      footnote: lastSync != null &&
              (saved || kind == OfflineClass.mixed)
          ? OfflineCopy.freshness(lastSync, arabic)
          : null,
    );
  }

  final bool arabic;
  final String body;
  final String? title;
  final String? footnote;
  final EdgeInsets margin;

  @override
  Widget build(BuildContext context) {
    final amber = DesktopTokens.warning;
    final stamp = footnote;
    return Padding(
      padding: margin,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(
          horizontal: DesktopTokens.space16,
          vertical: DesktopTokens.space12,
        ),
        decoration: BoxDecoration(
          color: amber.withValues(alpha: 0.08),
          border: Border.all(color: amber.withValues(alpha: 0.55)),
          borderRadius: BorderRadius.circular(DesktopTokens.radiusSmall),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // The same glyph the rail and the top bar use for a line that is
            // not there.
            Icon(Icons.wifi_off, size: 18, color: amber),
            const SizedBox(width: DesktopTokens.space12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title ?? OfflineCopy.title(arabic),
                    style: DesktopType.label.style(
                      arabic: arabic,
                      color: DesktopTokens.ink,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    body,
                    // The sentence is read, not glanced at: ink on the wash,
                    // with the amber kept for the heading and the border.
                    style: DesktopType.bodySmall.style(
                      arabic: arabic,
                      color: DesktopTokens.ink,
                    ),
                  ),
                  if (stamp != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      stamp,
                      style: DesktopType.meta.style(
                        arabic: arabic,
                        color: DesktopTokens.ink.withValues(alpha: 0.75),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// What a screen draws where a table, a list or a figure would be, when it has
/// nothing saved to show. It never draws a zero or an empty table: an empty
/// table with no line reads as "the company has none", which is a fact nobody
/// asked the server for.
class OfflineEmptyBody extends StatelessWidget {
  const OfflineEmptyBody({
    super.key,
    required this.arabic,
    required this.kind,
    this.hasSavedRows = false,
  });

  final bool arabic;
  final OfflineClass kind;

  /// True when the screen is already drawing saved rows elsewhere: then the
  /// sentence says the rows are the saved copy rather than nothing being here.
  final bool hasSavedRows;

  /// Silent: the strip above already said the one true thing about this
  /// screen. A second sentence under it was a second story about the same
  /// missing line, and on /clients the two contradicted each other.
  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}


/// Text that disappears while the strip is already saying there is no line.
///
/// A page's own "couldn't load" sentence under an amber strip that says the
/// same thing is a second voice for one fact; this keeps the sentence for the
/// case it is true in - a real failure on a live connection - and hides it
/// otherwise.
class OfflineSilent extends StatelessWidget {
  const OfflineSilent(this.text, {super.key, this.style});

  final String text;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) => OfflineScope.isOffline(context)
      ? const SizedBox.shrink()
      : Text(text, style: style);
}
