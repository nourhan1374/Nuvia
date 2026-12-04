import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import 'motion.dart';

/// Glowing full moon with a softly pulsing halo — NUVIA's mark.
class FullMoon extends StatefulWidget {
  const FullMoon({super.key, this.size = 96});
  final double size;

  @override
  State<FullMoon> createState() => _FullMoonState();
}

class _FullMoonState extends State<FullMoon> with SingleTickerProviderStateMixin, LoopingAnimation {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 4));

  @override
  AnimationController get loop => _c;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(widget.size), painter: _MoonPainter(_c));
}

class _MoonPainter extends CustomPainter {
  _MoonPainter(this.a) : super(repaint: a);
  final Animation<double> a;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width * 0.3;
    final pulse = 0.8 + 0.2 * math.sin(a.value * math.pi * 2);
    canvas.drawCircle(
      c,
      size.width / 2,
      Paint()
        ..shader = RadialGradient(colors: [
          Colors.white.withValues(alpha: 0.45 * pulse),
          Colors.white.withValues(alpha: 0),
        ]).createShader(Rect.fromCircle(center: c, radius: size.width / 2)),
    );
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-0.35, -0.35),
          colors: [Colors.white, Color(0xFFDCE2FF)],
        ).createShader(Rect.fromCircle(center: c, radius: r)),
    );
    final crater = Paint()..color = const Color(0xFFC5CEF7).withValues(alpha: 0.7);
    canvas.drawCircle(c + Offset(r * 0.32, -r * 0.18), r * 0.2, crater);
    canvas.drawCircle(c + Offset(-r * 0.35, r * 0.3), r * 0.13, crater);
    canvas.drawCircle(c + Offset(r * 0.12, r * 0.48), r * 0.09, crater);
    canvas.drawCircle(c + Offset(-r * 0.15, -r * 0.45), r * 0.07, crater);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class NuviaWordmark extends StatelessWidget {
  const NuviaWordmark({super.key, this.size = 22});
  final double size;

  @override
  Widget build(BuildContext context) {
    return ShaderMask(
      shaderCallback: (r) => const LinearGradient(colors: [Colors.white, AppColors.lavender]).createShader(r),
      blendMode: BlendMode.srcIn,
      child: Text('NUVIA', style: AppText.display(size, weight: FontWeight.w700, spacing: size * 0.35)),
    );
  }
}
