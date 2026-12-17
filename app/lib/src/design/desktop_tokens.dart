// Keep the same Material import as the app until its dependency migrates.
// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

/// Opt-in dark desktop theme under review. Does not change the shipped theme.
abstract final class DesktopTokens {
  // Depth ladder and decorative hairlines match the dark web theme.
  static const canvas = Color(0xFF080809);
  static const sunken = Color(0xFF050506);
  static const column = Color(0xFF16171A);
  static const raised = Color(0xFF1F2024);
  static const overlay = Color(0xFF2A2B30);
  static const hairline = Color(0xFF363736);
  static const cardEdge = Color(0xFF3D4048);
  static const topEdge = Color(0x0EFFFFFF);
  // Use this edge (not a decorative hairline) when an outline identifies an
  // interactive field without a contrasting fill.
  static const controlEdge = Color(0xFF737784);

  static const ink = Color(0xFFF4F4F6);
  static const secondary = Color(0xFFB6B8BD);
  static const meta = Color(0xFFA2A6AE);
  static const accent = Color(0xFFC9A961);
  static const accentStrong = Color(0xFFD4AF37);
  static const accentSoft = Color(0xFF2F2713);
  static const brandGold = Color(0xFFEBC81A);
  static const onAccent = Color(0xFF14110A);
  static const success = Color(0xFFE3D0A4);
  static const warning = Color(0xFFEDAF61);
  static const danger = Color(0xFFFF8E87);
  static const info = Color(0xFF9FB9D3);
  static const focus = brandGold;
  static const hoverWash = Color(0x0CFFFFFF);
  static const pressedWash = Color(0x18FFFFFF);
  static const darkHoverWash = Color(0x14000000);
  static const darkPressedWash = Color(0x29000000);
  static const focusWidth = 2.0;

  static const space2 = 2.0;
  static const space4 = 4.0;
  static const space8 = 8.0;
  static const space12 = 12.0;
  static const space16 = 16.0;
  static const space20 = 20.0;
  static const space24 = 24.0;
  static const space32 = 32.0;
  static const space40 = 40.0;
  static const space48 = 48.0;
  static const radiusSmall = 10.0;
  static const radiusField = 14.0;
  static const radiusCard = 18.0;
  static const radiusSheet = 22.0;
  static const cardLift = BoxShadow(
    color: Color(0x73000000),
    offset: Offset(0, 1),
    blurRadius: 2,
  );
  static const overlayLift = BoxShadow(
    color: Color(0x80000000),
    offset: Offset(0, 10),
    blurRadius: 26,
  );

  static const fast = Duration(milliseconds: 220);
  static const medium = Duration(milliseconds: 380);
  static const slow = Duration(milliseconds: 650);
  static const easeOut = Cubic(0.22, 1, 0.36, 1);

  static Duration duration(BuildContext context, Duration nominal) =>
      MediaQuery.disableAnimationsOf(context) ||
          MediaQuery.accessibleNavigationOf(context)
      ? Duration.zero
      : nominal;

  static Color stateWash(Set<WidgetState> states, {bool onGold = false}) {
    if (states.contains(WidgetState.disabled)) return Colors.transparent;
    if (states.contains(WidgetState.pressed)) {
      return onGold ? darkPressedWash : pressedWash;
    }
    if (states.contains(WidgetState.hovered)) {
      return onGold ? darkHoverWash : hoverWash;
    }
    return Colors.transparent;
  }
}

enum DesktopType {
  wordmark,
  screenTitle,
  section,
  cardTitle,
  body,
  bodySmall,
  value,
  valueLarge,
  label,
  meta;

  TextStyle style({required bool arabic, Color? color}) {
    final (size, height, weight) = switch (this) {
      wordmark => (16.0, 1.10, FontWeight.w800),
      screenTitle => (
        arabic ? 23.0 : 22.0,
        arabic ? 1.50 : 1.25,
        FontWeight.w800,
      ),
      section => (arabic ? 17.0 : 16.0, arabic ? 1.50 : 1.35, FontWeight.w700),
      cardTitle => (
        arabic ? 15.0 : 14.0,
        arabic ? 1.65 : 1.45,
        FontWeight.w700,
      ),
      body => (arabic ? 15.0 : 14.0, arabic ? 1.70 : 1.55, FontWeight.w400),
      bodySmall => (
        arabic ? 14.0 : 13.0,
        arabic ? 1.60 : 1.45,
        FontWeight.w400,
      ),
      value => (arabic ? 17.0 : 16.0, arabic ? 1.50 : 1.25, FontWeight.w700),
      valueLarge => (
        arabic ? 17.0 : 16.0,
        arabic ? 1.45 : 1.20,
        FontWeight.w700,
      ),
      label => (arabic ? 13.0 : 12.0, arabic ? 1.50 : 1.35, FontWeight.w700),
      meta => (arabic ? 12.0 : 11.0, arabic ? 1.55 : 1.45, FontWeight.w600),
    };
    return TextStyle(
      fontFamily: arabic ? 'Cairo' : 'Segoe UI',
      fontFamilyFallback: const ['Cairo'],
      fontSize: size,
      height: height,
      fontWeight: weight,
      fontVariations: [FontVariation.weight(weight.value.toDouble())],
      letterSpacing: arabic ? 0 : null,
      color: color ?? (this == meta ? DesktopTokens.meta : DesktopTokens.ink),
      fontFeatures: this == value || this == valueLarge
          ? const [FontFeature.tabularFigures()]
          : null,
    );
  }
}
