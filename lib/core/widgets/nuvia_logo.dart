import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../theme/app_theme.dart';

/// NUVIA's mark: a tiny flat sleeper on the smart mattress inside a round
/// badge, matching the bed illustration used across the app. Static; wrap it
/// in [Floating] for a gentle bob.
class SleeperBadge extends StatelessWidget {
  const SleeperBadge({super.key, this.size = 96});
  final double size;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: const _SleeperBadgePainter());
}

class _SleeperBadgePainter extends CustomPainter {
  const _SleeperBadgePainter();

  @override
  void paint(Canvas canvas, Size size) {
    // Drawn on a 100 × 100 grid, scaled to the requested size.
    canvas.save();
    canvas.scale(size.width / 100);
    Paint solid(Color c) => Paint()..color = c;

    canvas.drawCircle(const Offset(50, 50), 46, solid(AppColors.surface));
    canvas.drawCircle(
      const Offset(50, 50),
      46,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = AppColors.lavender.withValues(alpha: 0.5),
    );
    // mattress and its sleeping surface
    canvas.drawRRect(RRect.fromLTRBR(18, 58, 82, 74, const Radius.circular(6)), solid(const Color(0xFF8D9AF8)));
    canvas.drawRRect(RRect.fromLTRBR(18, 58, 82, 63, const Radius.circular(3)), solid(const Color(0xFFE6EAFF)));
    // pillow, hair, face
    canvas.drawOval(Rect.fromCenter(center: const Offset(31, 55), width: 22, height: 12), solid(const Color(0xFFF5F6FF)));
    canvas.drawCircle(const Offset(30, 48), 7.5, solid(const Color(0xFF2E1F4F)));
    canvas.drawCircle(const Offset(32, 49.5), 5.6, solid(const Color(0xFFF7CDB0)));
    // duvet over the body
    canvas.drawPath(
      Path()
        ..moveTo(38, 58)
        ..cubicTo(40, 50, 46, 48, 52, 49)
        ..cubicTo(58, 50, 60, 45, 66, 45)
        ..cubicTo(74, 45, 80, 50, 82, 58)
        ..close(),
      solid(const Color(0xFFA48FF7)),
    );
    // two little z's
    final z = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(
      Path()
        ..moveTo(58, 30)
        ..lineTo(65, 30)
        ..lineTo(58, 38)
        ..lineTo(65, 38),
      z
        ..strokeWidth = 2.4
        ..color = Colors.white,
    );
    canvas.drawPath(
      Path()
        ..moveTo(68, 20)
        ..lineTo(73, 20)
        ..lineTo(68, 26)
        ..lineTo(73, 26),
      z
        ..strokeWidth = 2
        ..color = Colors.white.withValues(alpha: 0.7),
    );
    canvas.restore();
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
