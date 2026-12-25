// Keep the same Material import as the app until its dependency migrates.
// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

/// Opt-in dark desktop theme under review. Does not change the shipped theme.
abstract final class DesktopTokens {
  /// The Arabic face the program ships, and the Latin face the pages draw in.
  ///
  /// Named once here so a surface that sets its own style cannot quietly pick a
  /// different family from the rest of the program - which is exactly how the
  /// board card ended up depending on whatever the ambient theme resolved to.
  static const arabicFamily = 'Cairo';
  static const latinFamily = 'Segoe UI';

  /// What is behind either family: the Arabic face, so an Arabic run inside an
  /// English string still has glyphs.
  static const familyFallback = <String>['Cairo'];

  /// The Latin face the board card's text is drawn in today.
  ///
  /// The theme is Proxima Nova; the tokens' own Latin face is Segoe UI. The card
  /// keeps Proxima Nova when it starts naming its family, so naming it cannot
  /// restyle the English card - the point is to stop inheriting, not to change
  /// how it looks.
  static const cardLatinFamily = 'Proxima Nova';

  // Depth ladder and decorative hairlines match the dark web theme.
  static const canvas = Color(0xFF080809);
  static const sunken = Color(0xFF050506);
  static const column = Color(0xFF16171A);
  static const raised = Color(0xFF1F2024);
  static const overlay = Color(0xFF2A2B30);
  static const hairline = Color(0xFF363736);
  static const cardEdge = Color(0xFF3D4048);
  /// The web's --glass-border, white at 7%: the rim of a raised card and of
  /// the top bar. A grey rim reads as a drawn line; the web's rim reads as a
  /// lit edge, which is how the same card sits on a near-black page.
  static const cardRim = Color(0x12FFFFFF);
  static const topEdge = Color(0x0EFFFFFF);
  // Use this edge (not a decorative hairline) when an outline identifies an
  // interactive field without a contrasting fill.
  static const controlEdge = Color(0xFF737784);

  static const ink = Color(0xFFF4F4F6);
  // The web's own greys are --text-secondary #8A8D93 and --text-muted #7F838C.
  // Neither clears the 4.5:1 floor this palette keeps on all four dark
  // surfaces (4.25 and 3.72 on --surface-overlay), so secondary takes the
  // web's Midnight value and meta is lifted along the same hue until it
  // passes. See docs/desktop-design-tokens.md.
  static const secondary = Color(0xFF94979D); // web midnight; 4.82 on overlay
  static const meta = Color(0xFF8E929A); // web #7F838C lifted; 4.53 on overlay
  static const accent = Color(0xFFC9A961);
  static const accentStrong = Color(0xFFD4AF37);
  static const accentSoft = Color(0xFF2F2713);
  static const brandGold = Color(0xFFEBC81A);
  static const onAccent = Color(0xFF14110A);
  // Status colours are the web's, lifted only as far as the contrast floor
  // needs: warning is the web's value untouched, the other three are the same
  // hue raised until each clears 4.5:1 on --surface-overlay. The previous
  // values were cream and pale orange, tuned for contrast on their own and a
  // long way from the web's green and red.
  static const success = Color(0xFF4DA17E); // web #4A9B7A, lifted; 4.52
  static const warning = Color(0xFFC2872F); // web, untouched; 4.57
  static const danger = Color(0xFFC87E78); // web #B5524A, lifted; 4.51
  static const info = Color(0xFF7B94B0); // web #6E8AA8, lifted; 4.51

  /// The board card's status lamps. These are not semantic tokens on the web
  /// either: `.pcard-lamp-*` in app.css are literals, and the lamp is brighter
  /// than the badge word beside it.
  static const lampDone = Color(0xFF2E9E5B);
  static const lampWait = Color(0xFFE5A100);
  static const lampWork = Color(0xFFE5484D);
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

  /// The web's --shadow-lg: a sheet that leaves the window's own plane.
  static const sheetLift = BoxShadow(
    color: Color(0x99000000),
    offset: Offset(0, 28),
    blurRadius: 70,
  );

  /// The web's --shadow-lift, the shadow a card takes when it is hovered.
  static const hoverLift = <BoxShadow>[
    BoxShadow(color: Color(0x8C000000), offset: Offset(0, 18), blurRadius: 40),
    BoxShadow(color: Color(0x66000000), offset: Offset(0, 4), blurRadius: 12),
  ];

  // The web shortened its two short durations on 2026-12-17 (--motion-fast
  // 120ms, --motion-base 160ms) so a card moves instead of jumping. These
  // follow, or the desktop reads as the slower of the two systems.
  static const fast = Duration(milliseconds: 120);
  static const medium = Duration(milliseconds: 160);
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
      fontFamily: arabic
          ? DesktopTokens.arabicFamily
          : DesktopTokens.latinFamily,
      fontFamilyFallback: DesktopTokens.familyFallback,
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
