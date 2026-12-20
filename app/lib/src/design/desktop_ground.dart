import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'desktop_tokens.dart';

/// The page ground: the web's canvas and the two gold glows it paints on the
/// app frame.
///
/// The live site's `.app-frame` is not a flat black. It carries two radial
/// glows, both rgba(237, 201, 25, 0.06) fading to nothing:
///
///   radial-gradient(1100px 520px at 88% -8%, ... 62%)
///   radial-gradient(900px 480px at -10% 105%, ... 60%)
///
/// One warms the top-right corner, one the bottom-left. They are what makes
/// the site's near-black read as lit rather than switched off, and the desktop
/// had a flat fill. Painted once, here, behind the whole workspace.
class DesktopGround extends StatelessWidget {
  const DesktopGround({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(color: DesktopTokens.canvas),
    child: CustomPaint(painter: const _GroundGlowPainter(), child: child),
  );
}

class _GroundGlowPainter extends CustomPainter {
  const _GroundGlowPainter();

  /// rgba(237, 201, 25, 0.06), the glow's colour in both corners.
  static const _glow = Color(0x0FEDC919);

  @override
  void paint(Canvas canvas, Size size) {
    // Top-right, 1100 by 520, transparent at 62% of its reach.
    _ellipse(
      canvas,
      size,
      center: Offset(size.width * 0.88, size.height * -0.08),
      radiusX: 1100,
      radiusY: 520,
      fade: 0.62,
    );
    // Bottom-left, 900 by 480, transparent at 60%.
    _ellipse(
      canvas,
      size,
      center: Offset(size.width * -0.10, size.height * 1.05),
      radiusX: 900,
      radiusY: 480,
      fade: 0.60,
    );
  }

  void _ellipse(
    Canvas canvas,
    Size size, {
    required Offset center,
    required double radiusX,
    required double radiusY,
    required double fade,
  }) {
    // A radial gradient is round; the web's are ellipses. Scale the gradient
    // about its own centre rather than the canvas, so the glow keeps its
    // position and only its height is squeezed.
    final squash = radiusY / radiusX;
    final matrix = Matrix4.identity()
      ..translate(center.dx, center.dy)
      ..scale(1.0, squash)
      ..translate(-center.dx, -center.dy);
    final shader = ui.Gradient.radial(
      center,
      radiusX,
      const [_glow, Color(0x00EDC919)],
      [0.0, fade],
      TileMode.clamp,
      Float64List.fromList(matrix.storage),
    );
    canvas.drawRect(Offset.zero & size, Paint()..shader = shader);
    shader.dispose();
  }

  @override
  bool shouldRepaint(covariant _GroundGlowPainter oldDelegate) => false;
}
