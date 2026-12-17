// Keep the same Material import as the app until its dependency migrates.
// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'desktop_tokens.dart';

enum DesktopSurfaceTier { column, card, overlay }

/// A frame, not a layout. The caller owns its sizing, contents and behavior.
class DesktopSurface extends StatelessWidget {
  const DesktopSurface({
    super.key,
    required this.tier,
    required this.child,
    this.padding,
  });

  final DesktopSurfaceTier tier;
  final EdgeInsetsGeometry? padding;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final (fill, edge, radius, shadow) = switch (tier) {
      DesktopSurfaceTier.column => (
        DesktopTokens.column,
        DesktopTokens.hairline,
        DesktopTokens.radiusCard,
        null,
      ),
      DesktopSurfaceTier.card => (
        DesktopTokens.raised,
        DesktopTokens.cardEdge,
        DesktopTokens.radiusCard,
        DesktopTokens.cardLift,
      ),
      DesktopSurfaceTier.overlay => (
        DesktopTokens.overlay,
        DesktopTokens.cardEdge,
        DesktopTokens.radiusSheet,
        DesktopTokens.overlayLift,
      ),
    };
    final rounding = BorderRadius.circular(radius);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: rounding,
        boxShadow: shadow == null ? null : [shadow],
      ),
      child: Material(
        color: fill,
        shape: RoundedRectangleBorder(
          side: BorderSide(color: edge),
          borderRadius: rounding,
        ),
        child: Ink(
          // Short tonal transition across the top only. No blur or glow and
          // no layer animation; the fill alone still identifies the tier.
          decoration: BoxDecoration(
            borderRadius: rounding,
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [DesktopTokens.topEdge, Colors.transparent],
              stops: [0, 0.42],
            ),
          ),
          child: padding == null
              ? child
              : Padding(padding: padding!, child: child),
        ),
      ),
    );
  }
}
