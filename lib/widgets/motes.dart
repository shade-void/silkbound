import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Slow luminous motes drifting upward, for use behind the library grid.
///
/// Deliberately cheap: no blur filters (expensive on mid-range phones), just
/// layered translucent circles. 24 motes on a repeating 40-second cycle costs
/// almost nothing, and the M51 shouldn't drop a frame.
class MoteField extends StatefulWidget {
  const MoteField({
    super.key,
    this.count = 24,
    this.color = const Color(0xFF9AA6B8),
    this.maxRadius = 2.6,
    this.child,
  });

  final int count;
  final Color color;
  final double maxRadius;
  final Widget? child;

  @override
  State<MoteField> createState() => _MoteFieldState();
}

class _MoteFieldState extends State<MoteField>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final List<_Mote> _motes;

  @override
  void initState() {
    super.initState();
    // Fixed seed so the drift pattern is the same every launch — it should
    // feel like a place, not like noise.
    final rng = math.Random(0x5117);
    _motes = List.generate(widget.count, (_) => _Mote.random(rng));

    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 40),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned.fill(
          child: RepaintBoundary(
            child: AnimatedBuilder(
              animation: _controller,
              builder: (context, _) => CustomPaint(
                painter: _MotePainter(
                  motes: _motes,
                  t: _controller.value,
                  color: widget.color,
                  maxRadius: widget.maxRadius,
                ),
                size: Size.infinite,
              ),
            ),
          ),
        ),
        if (widget.child != null) Positioned.fill(child: widget.child!),
      ],
    );
  }
}

class _Mote {
  _Mote({
    required this.x,
    required this.phase,
    required this.speed,
    required this.sway,
    required this.swayRate,
    required this.radius,
    required this.brightness,
    required this.pulsePhase,
  });

  /// Horizontal position, 0..1 of width.
  final double x;

  /// Where in its own rise the mote starts, so they don't move in lockstep.
  final double phase;

  /// Rises per full cycle — under 1 means it doesn't finish, which is fine.
  final double speed;

  final double sway;
  final double swayRate;
  final double radius;
  final double brightness;
  final double pulsePhase;

  factory _Mote.random(math.Random rng) => _Mote(
        x: rng.nextDouble(),
        phase: rng.nextDouble(),
        speed: 0.5 + rng.nextDouble() * 0.8,
        sway: 6 + rng.nextDouble() * 22,
        swayRate: 0.6 + rng.nextDouble() * 1.6,
        radius: 0.35 + rng.nextDouble() * 0.65,
        brightness: 0.18 + rng.nextDouble() * 0.5,
        pulsePhase: rng.nextDouble(),
      );
}

class _MotePainter extends CustomPainter {
  _MotePainter({
    required this.motes,
    required this.t,
    required this.color,
    required this.maxRadius,
  });

  final List<_Mote> motes;
  final double t;
  final Color color;
  final double maxRadius;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..style = PaintingStyle.fill;

    for (final m in motes) {
      // Rise from just below the bottom to just above the top, wrapping.
      final progress = (m.phase + t * m.speed) % 1.0;
      final y = size.height * (1.15 - progress * 1.3);

      final sway =
          math.sin((t * m.swayRate + m.phase) * 2 * math.pi) * m.sway;
      final x = size.width * m.x + sway;

      // Fade in and out at the extremes so nothing pops.
      final edge = (math.sin(progress * math.pi)).clamp(0.0, 1.0);

      // A slow independent pulse keeps the field from feeling mechanical.
      final pulse =
          0.72 + 0.28 * math.sin((t * 2.2 + m.pulsePhase) * 2 * math.pi);

      final alpha = m.brightness * edge * pulse;
      if (alpha <= 0.01) continue;

      final r = maxRadius * m.radius;

      // Three stacked circles approximate a glow far more cheaply than a
      // MaskFilter blur, which is a real cost on mid-range GPUs.
      paint.color = color.withValues(alpha: alpha * 0.10);
      canvas.drawCircle(Offset(x, y), r * 3.4, paint);

      paint.color = color.withValues(alpha: alpha * 0.22);
      canvas.drawCircle(Offset(x, y), r * 1.9, paint);

      paint.color = color.withValues(alpha: alpha);
      canvas.drawCircle(Offset(x, y), r, paint);
    }
  }

  @override
  bool shouldRepaint(_MotePainter old) => old.t != t || old.color != color;
}
