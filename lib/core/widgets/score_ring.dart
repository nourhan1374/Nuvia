import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';

/// Animated circular progress with a gradient arc and glowing tip.
class ScoreRing extends StatelessWidget {
  const ScoreRing({
    super.key,
    required this.value,
    this.size = 150,
    this.stroke = 13,
    this.colors = const [AppColors.violet, AppColors.sky, AppColors.teal],
    this.centerBuilder,
    this.duration = const Duration(milliseconds: 1500),
  });

  final double value; // 0..1
  final double size;
  final double stroke;
  final List<Color> colors;
  final Widget Function(double animatedValue)? centerBuilder;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: value),
      duration: duration,
      curve: Curves.easeOutCubic,
      builder: (context, v, _) => SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          painter: _RingPainter(v, stroke, colors),
          child: centerBuilder == null ? null : Center(child: centerBuilder!(v)),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.v, this.stroke, this.colors);
  final double v;
  final double stroke;
  final List<Color> colors;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(stroke / 2 + 4);
    final center = rect.center;
    final radius = rect.width / 2;

    canvas.drawArc(
      rect,
      0,
      math.pi * 2,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..color = Colors.white.withValues(alpha: 0.06),
    );

    if (v <= 0) return;
    final sweep = math.pi * 2 * v.clamp(0.0, 1.0);
    final shader = SweepGradient(
      colors: [...colors, colors.first],
      transform: const GradientRotation(-math.pi / 2),
    ).createShader(rect);

    canvas.drawArc(
      rect,
      -math.pi / 2,
      sweep,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke + 6
        ..strokeCap = StrokeCap.round
        ..shader = shader
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
    );
    canvas.drawArc(
      rect,
      -math.pi / 2,
      sweep,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round
        ..shader = shader,
    );

    final a = -math.pi / 2 + sweep;
    final tip = center + Offset(math.cos(a), math.sin(a)) * radius;
    canvas.drawCircle(tip, stroke * 0.32, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(covariant _RingPainter old) => old.v != v || old.colors != colors;
}
