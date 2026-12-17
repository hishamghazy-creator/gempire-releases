import 'package:flutter/material.dart';

import 'strings.dart';

/// The ERP's look: dark surfaces, gold accent. Kept deliberately close to the
/// web and the phone so the desktop build does not look like a fourth product.
class ErpTheme {
  static const gold = Color(0xFFC8A24A);
  static const bg = Color(0xFF0E0E10);
  static const card = Color(0xFF17171A);
  static const line = Color(0xFF26262B);
  static const text = Color(0xFFECE9E2);
  static const dim = Color(0xFF9A958A);
  static const red = Color(0xFFE0574F);
  static const amber = Color(0xFFD9A441);
  static const green = Color(0xFF4FA86B);

  static ThemeData build({String? fontFamily, List<String>? fontFamilyFallback}) {
    final base = ThemeData.dark(useMaterial3: true);
    return base.copyWith(
      scaffoldBackgroundColor: bg,
      colorScheme: base.colorScheme.copyWith(primary: gold, surface: card, error: red),
      textTheme: base.textTheme.apply(
        bodyColor: text,
        displayColor: text,
        fontFamily: fontFamily,
        fontFamilyFallback: fontFamilyFallback,
      ),
      appBarTheme: const AppBarTheme(backgroundColor: bg, elevation: 0, foregroundColor: gold),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: const Color(0xFF101013),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: line),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: line),
        ),
        labelStyle: const TextStyle(color: dim),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: gold,
          foregroundColor: const Color(0xFF141414),
          textStyle: TextStyle(
            fontWeight: FontWeight.w600,
            fontFamily: fontFamily,
            fontFamilyFallback: fontFamilyFallback,
          ),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        ),
      ),
      snackBarTheme: const SnackBarThemeData(backgroundColor: card, contentTextStyle: TextStyle(color: text)),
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
