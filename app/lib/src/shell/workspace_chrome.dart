import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter/services.dart';

import '../design/desktop_theme.dart';
import '../theme.dart';

const workspaceColors = (
  surface: DesktopTokens.raised,
  bar: DesktopTokens.column,
  overlay: DesktopTokens.overlay,
  border: DesktopTokens.hairline,
  strong: DesktopTokens.ink,
  muted: DesktopTokens.meta,
  accent: DesktopTokens.accentStrong,
  selectedFill: DesktopTokens.accentSoft,
  ok: ErpTheme.green,
  warn: DesktopTokens.warning,
  badge: ErpTheme.red,
);

Widget workspaceIcon(String key, double size, Color tint) => SvgPicture.asset(
  'assets/web_icons/$key.svg',
  width: size,
  height: size,
  colorFilter: ColorFilter.mode(tint, BlendMode.srcIn),
  // A deploy may introduce an icon before the next desktop asset refresh.
  // Keep the row/label visible; do not invent a replacement glyph.
  errorBuilder: (_, _, _) => SizedBox.square(dimension: size),
);

// flutter_svg does not apply stylesheet classes in SVG assets. Inline the
// original brand file's own fills at render time without changing its bytes,
// paths, colors or icon inventory.
final Future<String> _inlineBrand = rootBundle
    .loadString('assets/web_icons/g-icon.svg')
    .then((svg) {
      final rules = <String, String>{};
      for (final match in RegExp(
        r'\.(cls-\d+)\s*\{[^}]*?fill:\s*(#[0-9a-fA-F]+)',
      ).allMatches(svg)) {
        rules[match.group(1)!] = match.group(2)!;
      }
      return svg
          .replaceAll(RegExp(r'<style>[\s\S]*?</style>'), '')
          .replaceAllMapped(RegExp(r'class="(cls-\d+)"'), (match) {
            final fill = rules[match.group(1)];
            return fill == null ? match.group(0)! : 'fill="$fill"';
          });
    });

Widget workspaceBrand() => FutureBuilder<String>(
  future: _inlineBrand,
  builder: (_, snapshot) => snapshot.hasData
      ? SvgPicture.string(snapshot.data!, fit: BoxFit.contain)
      : const SizedBox.shrink(),
);

ThemeData workspaceTheme(bool arabic) => DesktopTheme.dark(arabic: arabic);
