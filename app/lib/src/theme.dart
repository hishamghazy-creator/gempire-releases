import 'package:flutter/material.dart';

import 'design/desktop_theme.dart';
import 'strings.dart';

/// The ERP's look: dark surfaces, gold accent, one palette.
///
/// Every value here is a [DesktopTokens] token, the same tokens the workspace
/// chrome and the board already draw from. The class keeps its name and its
/// constants because call sites across the app read `ErpTheme.card` and
/// `ErpTheme.dim`; what changed is where the values come from. The old literals
/// (a warmer page, a darker card, a duller gold, an 8px button) were a second
/// palette beside the web's, which is what made the desktop read as a
/// different product from the site.
class ErpTheme {
  static const gold = DesktopTokens.accent;
  static const bg = DesktopTokens.canvas;
  static const card = DesktopTokens.raised;
  static const line = DesktopTokens.hairline;
  static const text = DesktopTokens.ink;
  static const dim = DesktopTokens.secondary;
  static const red = DesktopTokens.danger;
  static const amber = DesktopTokens.warning;
  static const green = DesktopTokens.success;

  /// The unread badge on the bell and the mail icon. The web paints it
  /// #FF2D2D with a ring in the bar colour and a slow pulse. It is an
  /// indicator rather than text, so it is the one colour here the contrast
  /// floor does not lift.
  static const attention = Color(0xFFFF2D2D);

  static ThemeData build({String? fontFamily, List<String>? fontFamilyFallback}) {
    // The chrome and the board already draw from DesktopTheme; this makes the
    // rest of the app draw from it too, instead of from a second set of
    // literals. The fonts stay the app's own choice: Proxima Nova for Latin
    // with Cairo behind it for Arabic.
    final base = DesktopTheme.dark(arabic: true);
    if (fontFamily == null && fontFamilyFallback == null) return base;
    return base.copyWith(
      textTheme: base.textTheme.apply(
        fontFamily: fontFamily,
        fontFamilyFallback: fontFamilyFallback,
      ),
    );
  }
}

/// The little state chip used everywhere: synced, waiting, conflict, refused.
class SyncBadge extends StatelessWidget {
  const SyncBadge(this.state, {super.key, this.label});
  final String state;
  final String? label;

  static const _labels = {
    'synced': Ar.synced,
    'pending': Ar.waiting,
    'conflict': Ar.conflict,
    'rejected': Ar.refused,
    'gone': Ar.gone,
  };

  static const _colors = {
    'synced': ErpTheme.green,
    'pending': ErpTheme.amber,
    'conflict': ErpTheme.red,
    'rejected': ErpTheme.red,
    'gone': ErpTheme.dim,
  };

  @override
  Widget build(BuildContext context) {
    final color = _colors[state] ?? ErpTheme.dim;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        border: Border.all(color: color.withValues(alpha: 0.55)),
        borderRadius: BorderRadius.circular(5),
      ),
      child: Text(
        label ?? _labels[state] ?? state,
        style: TextStyle(color: color, fontSize: 11.5),
      ),
    );
  }
}
