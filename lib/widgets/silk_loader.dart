import 'dart:math' as math;

import 'package:flutter/material.dart';

/// A ring of motes turning slowly — the app's loading indicator.
///
/// Same visual language as the mote field, so loading reads as part of the
/// place rather than a Material widget dropped on top of it.
class SilkLoader extends StatefulWidget {
  const SilkLoader({
    super.key,
    this.size = 34,
    this.color = const Color(0xFFC9CDD4),
    this.dots = 8,
  });

  final double size;
  final Color color;
  final int dots;

  @override
  State<SilkLoader> createState() => _SilkLoaderState();
}

class _SilkLoaderState extends State<SilkLoader>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: SizedBox(
        width: widget.size,
        height: widget.size,
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) => CustomPaint(
            painter: _LoaderPainter(
              t: _controller.value,
              color: widget.color,
              dots: widget.dots,
            ),
          ),
        ),
      ),
    );
  }
}

class _LoaderPainter extends CustomPainter {
  _LoaderPainter({required this.t, required this.color, required this.dots});

  final double t;
  final Color color;
  final int dots;

  @override
  void paint(Canvas canvas, Size size) {
    final centre = Offset(size.width / 2, size.height / 2);
    final ringRadius = size.width / 2 * 0.78;
    final dotRadius = size.width * 0.055;
    final paint = Paint()..style = PaintingStyle.fill;

    for (var i = 0; i < dots; i++) {
      final fraction = i / dots;

      // Each dot trails the one ahead of it, so the ring reads as turning
      // rather than blinking.
      var lead = (fraction - t) % 1.0;
      if (lead < 0) lead += 1.0;

      // Sharp falloff: one bright dot with a short comet tail behind it.
      final alpha = math.pow(1.0 - lead, 2.6).toDouble();
      if (alpha <= 0.02) continue;

      final angle = fraction * 2 * math.pi - math.pi / 2;
      final at = centre +
          Offset(math.cos(angle) * ringRadius, math.sin(angle) * ringRadius);

      paint.color = color.withValues(alpha: alpha * 0.18);
      canvas.drawCircle(at, dotRadius * 2.6, paint);

      paint.color = color.withValues(alpha: alpha);
      canvas.drawCircle(at, dotRadius * (0.6 + alpha * 0.55), paint);
    }
  }

  @override
  bool shouldRepaint(_LoaderPainter old) => old.t != t || old.color != color;
}

/// Full-screen loading state: the seal inside a turning ring.
class SilkLoadingView extends StatelessWidget {
  const SilkLoadingView({super.key, this.message, this.showSeal = true});

  final String? message;
  final bool showSeal;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 108,
            height: 108,
            child: Stack(
              alignment: Alignment.center,
              children: [
                const SilkLoader(size: 108, dots: 10),
                if (showSeal)
                  Image.asset(
                    'assets/icon/ic_foreground.png',
                    width: 62,
                    height: 62,
                    cacheWidth: 124,
                    // Missing asset shouldn't break the loading state.
                    errorBuilder: (_, _, _) =>
                        const SizedBox(width: 62, height: 62),
                  ),
              ],
            ),
          ),
          if (message != null) ...[
            const SizedBox(height: 20),
            Text(
              message!,
              style: const TextStyle(
                fontFamily: 'Cinzel',
                fontSize: 12,
                letterSpacing: 2.0,
                color: Color(0xFF6E747E),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
