// Keep the same Material import as the app until its dependency migrates.
// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'desktop_tokens.dart';
export 'desktop_tokens.dart';

abstract final class DesktopTheme {
  /// Opt-in for review and isolated page work. The shell still uses ErpTheme.
  static ThemeData dark({required bool arabic}) {
    const focus = BorderSide(
      color: DesktopTokens.focus,
      width: DesktopTokens.focusWidth,
    );
    final base = ThemeData.dark(useMaterial3: true);
    TextStyle role(DesktopType type) => type.style(arabic: arabic);
    final inputRadius = BorderRadius.circular(DesktopTokens.radiusField);
    final buttonShape = RoundedRectangleBorder(borderRadius: inputRadius);
    final controlSize = const Size(40, 40);
    final outline = OutlineInputBorder(
      borderRadius: inputRadius,
      borderSide: const BorderSide(color: DesktopTokens.controlEdge),
    );
    ButtonStyle buttonStyle({required bool primary, required bool outlined}) =>
        ButtonStyle(
          foregroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.disabled)) {
              return DesktopTokens.meta;
            }
            if (primary && states.contains(WidgetState.focused)) {
              return DesktopTokens.focus;
            }
            return primary ? DesktopTokens.onAccent : DesktopTokens.ink;
          }),
          backgroundColor: WidgetStateProperty.resolveWith((states) {
            if (primary) {
              if (states.contains(WidgetState.disabled)) {
                return DesktopTokens.column;
              }
              if (states.contains(WidgetState.focused)) {
                return DesktopTokens.accentSoft;
              }
              return DesktopTokens.accent;
            }
            return Colors.transparent;
          }),
          overlayColor: WidgetStateProperty.resolveWith(
            (states) => DesktopTokens.stateWash(states, onGold: primary),
          ),
          side: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.focused)) return focus;
            if (outlined) {
              return BorderSide(
                color: states.contains(WidgetState.disabled)
                    ? DesktopTokens.cardEdge
                    : DesktopTokens.controlEdge,
              );
            }
            return BorderSide.none;
          }),
          minimumSize: WidgetStatePropertyAll(controlSize),
          padding: const WidgetStatePropertyAll(
            EdgeInsets.symmetric(horizontal: DesktopTokens.space16),
          ),
          textStyle: WidgetStatePropertyAll(
            role(DesktopType.label).copyWith(color: null),
          ),
          shape: WidgetStatePropertyAll(buttonShape),
          // Only opt-in implicit effects use the nominal durations. Clicks and
          // keyboard focus feedback must not wait, including in reduced motion.
          animationDuration: Duration.zero,
        );

    return base.copyWith(
      scaffoldBackgroundColor: DesktopTokens.canvas,
      focusColor: DesktopTokens.focus,
      dividerColor: DesktopTokens.hairline,
      colorScheme: base.colorScheme.copyWith(
        primary: DesktopTokens.accent,
        onPrimary: DesktopTokens.onAccent,
        primaryContainer: DesktopTokens.accentSoft,
        onPrimaryContainer: DesktopTokens.accentStrong,
        secondary: DesktopTokens.info,
        onSecondary: DesktopTokens.canvas,
        secondaryContainer: DesktopTokens.column,
        onSecondaryContainer: DesktopTokens.info,
        tertiary: DesktopTokens.success,
        onTertiary: DesktopTokens.canvas,
        tertiaryContainer: DesktopTokens.column,
        onTertiaryContainer: DesktopTokens.success,
        surface: DesktopTokens.raised,
        onSurface: DesktopTokens.ink,
        onSurfaceVariant: DesktopTokens.secondary,
        surfaceContainerLowest: DesktopTokens.sunken,
        surfaceContainerLow: DesktopTokens.column,
        surfaceContainer: DesktopTokens.raised,
        surfaceContainerHigh: DesktopTokens.overlay,
        surfaceContainerHighest: DesktopTokens.overlay,
        outline: DesktopTokens.controlEdge,
        outlineVariant: DesktopTokens.cardEdge,
        error: DesktopTokens.danger,
        onError: DesktopTokens.canvas,
        errorContainer: DesktopTokens.column,
        onErrorContainer: DesktopTokens.danger,
        surfaceTint: Colors.transparent,
      ),
      textTheme: base.textTheme.copyWith(
        displayLarge: role(DesktopType.screenTitle),
        displayMedium: role(DesktopType.screenTitle),
        displaySmall: role(DesktopType.screenTitle),
        headlineLarge: role(DesktopType.screenTitle),
        headlineMedium: role(DesktopType.section),
        headlineSmall: role(DesktopType.section),
        titleLarge: role(DesktopType.section),
        titleMedium: role(DesktopType.cardTitle),
        titleSmall: role(DesktopType.cardTitle),
        bodyLarge: role(DesktopType.body),
        bodyMedium: role(DesktopType.body),
        bodySmall: role(DesktopType.bodySmall),
        labelLarge: role(DesktopType.label),
        labelMedium: role(DesktopType.label),
        labelSmall: role(DesktopType.meta),
      ),
      inputDecorationTheme: InputDecorationThemeData(
        filled: true,
        fillColor: DesktopTokens.sunken,
        border: outline,
        enabledBorder: outline,
        focusedBorder: outline.copyWith(borderSide: focus),
        errorBorder: outline.copyWith(
          borderSide: const BorderSide(color: DesktopTokens.danger),
        ),
        focusedErrorBorder: outline.copyWith(
          borderSide: const BorderSide(
            color: DesktopTokens.danger,
            width: DesktopTokens.focusWidth,
          ),
        ),
        labelStyle: role(
          DesktopType.label,
        ).copyWith(color: DesktopTokens.secondary),
        hintStyle: role(DesktopType.body).copyWith(color: DesktopTokens.meta),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: buttonStyle(primary: true, outlined: false),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: buttonStyle(primary: true, outlined: false),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: buttonStyle(primary: false, outlined: true),
      ),
      textButtonTheme: TextButtonThemeData(
        style: buttonStyle(primary: false, outlined: false),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: buttonStyle(primary: false, outlined: false).copyWith(
          padding: const WidgetStatePropertyAll(
            EdgeInsets.all(DesktopTokens.space8),
          ),
        ),
      ),
    );
  }
}
