import 'dart:convert';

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

final _webIcons = _PresentationSvgBundle();

Widget workspaceIcon(String key, double size, Color tint) => SvgPicture.asset(
  'assets/web_icons/$key.svg',
  bundle: _webIcons,
  width: size,
  height: size,
  colorFilter: ColorFilter.mode(tint, BlendMode.srcIn),
  // A deploy may introduce an icon before the next desktop asset refresh.
  // Keep the row/label visible; do not invent a replacement glyph.
  errorBuilder: (_, _, _) => SizedBox.square(dimension: size),
);

Widget workspaceBrand() => SvgPicture.asset(
  'assets/web_icons/g-icon.svg',
  bundle: _webIcons,
  fit: BoxFit.contain,
);

class _PresentationSvgBundle extends CachingAssetBundle {
  final _normalized = <String, Future<ByteData>>{};

  @override
  Future<ByteData> load(String key) => _normalized.putIfAbsent(key, () async {
    final bytes = await rootBundle.load(key);
    final input = utf8.decode(
      bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
    );
    return ByteData.sublistView(
      Uint8List.fromList(utf8.encode(inlineIconPresentation(input))),
    );
  });
}

/// Flutter's SVG renderer ignores stylesheet selectors. These bundled web
/// exports use simple class rules; turn their presentation properties into
/// equivalent attributes at render time without modifying the shared assets.
/// In particular, even-odd holes must survive the desktop's monochrome mask.
String inlineIconPresentation(String input) {
  final sheets = RegExp(r'<style\b[^>]*>([\s\S]*?)</style>');
  final rules = <String, Map<String, String>>{};
  final selector = RegExp(r'^\.([a-zA-Z0-9_-]+)$');
  final value = RegExp(r'^[a-zA-Z0-9#_.%\-]+$');
  const properties = {
    'fill',
    'fill-rule',
    'clip-rule',
    'stroke',
    'stroke-width',
    'display',
    'visibility',
  };
  for (final sheet in sheets.allMatches(input)) {
    for (final rule in RegExp(
      r'([^{}]+)\{([^{}]+)\}',
    ).allMatches(sheet.group(1)!)) {
      final attrs = <String, String>{};
      for (final declaration in rule.group(2)!.split(';')) {
        final pair = declaration.split(':');
        if (pair.length != 2) continue;
        final property = pair[0].trim();
        final content = pair[1].trim();
        if (properties.contains(property) && value.hasMatch(content)) {
          attrs[property] = content;
        }
      }
      for (final part in rule.group(1)!.split(',')) {
        final name = selector.firstMatch(part.trim())?.group(1);
        if (name != null) rules.putIfAbsent(name, () => {}).addAll(attrs);
      }
    }
  }
  if (rules.isEmpty) return input;
  return input.replaceAll(sheets, '').replaceAllMapped(
    RegExp(r'<[^/!?][^>]*\bclass="([^"]+)"[^>]*>'),
    (match) {
      final attrs = <String, String>{};
      for (final name in match.group(1)!.split(RegExp(r'\s+'))) {
        attrs.addAll(rules[name] ?? const {});
      }
      var tag = match.group(0)!;
      for (final attr in attrs.entries) {
        final existing = RegExp(' ${attr.key}="[^"]*"');
        final property = ' ${attr.key}="${attr.value}"';
        tag = existing.hasMatch(tag)
            ? tag.replaceFirst(existing, property)
            : tag.replaceFirst(
                RegExp(r'/?>$'),
                '$property${tag.endsWith('/>') ? '/>' : '>'}',
              );
      }
      return tag;
    },
  );
}

ThemeData workspaceTheme(bool arabic) => DesktopTheme.dark(arabic: arabic);
