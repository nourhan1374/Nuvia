import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';

/// The royal-blue night sky used behind every screen: twinkling stars,
/// four-point sparkles, a glowing full moon, shooting stars and two layers of
/// soft clouds drifting along the bottom.
class StarfieldBackground extends StatefulWidget {
  const StarfieldBackground({
    super.key,
    required this.child,
    this.starCount = 90,
    this.intensity = 1,
    this.showMoon = true,
    this.showClouds = true,
    this.cloudHeight = 0.24,
  });

  final Widget child;
  final int starCount;
  final double intensity;
  final bool showMoon;
  final bool showClouds;
  final double cloudHeight; // fraction of the screen covered by clouds

  @override
  State<StarfieldBackground> createState() => _StarfieldBackgroundState();
}

class _Star {
  _Star(this.x, this.y, this.r, this.phase, this.speed, this.sparkle);
  final double x, y, r, phase;
  final int speed;
  final bool sparkle;
}

class _StarfieldBackgroundState extends State<StarfieldBackground> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 40))
    ..repeat();
  late final List<_Star> _stars;

  @override
  void initState() {
    super.initState();
    final rnd = math.Random(11);
    _stars = List.generate(
      widget.starCount,
      (i) => _Star(
        rnd.nextDouble(),
        rnd.nextDouble() * 0.8,
        rnd.nextDouble() * 1.2 + 0.4,
        rnd.nextDouble() * math.pi * 2,
        rnd.nextInt(5) + 2,
        i % 11 == 0,
      ),
    );
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        const DecoratedBox(decoration: BoxDecoration(gradient: AppColors.night)),
        RepaintBoundary(
          child: CustomPaint(
            painter: _SkyPainter(_c, _stars, widget.intensity, widget.showMoon, widget.showClouds, widget.cloudHeight),
          ),
        ),
        widget.child,
      ],
    );
  }
}

class _SkyPainter extends CustomPainter {
  _SkyPainter(this.anim, this.stars, this.intensity, this.moon, this.clouds, this.cloudHeight) : super(repaint: anim);

  final Animation<double> anim;
  final List<_Star> stars;
  final double intensity;
  final bool moon;
  final bool clouds;
  final double cloudHeight;

  @override
  void paint(Canvas canvas, Size size) {
    final v = anim.value;
    final t = v * math.pi * 2;

    // Soft light bloom in the middle of the sky.
    final bloomC = Offset(size.width * 0.7, size.height * 0.45);
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = RadialGradient(colors: [
          const Color(0xFF4A5BEA).withValues(alpha: 0.35 * intensity),
          const Color(0xFF4A5BEA).withValues(alpha: 0),
        ]).createShader(Rect.fromCircle(center: bloomC, radius: size.width * 0.9)),
    );

    // Stars
    final star = Paint();
    for (final s in stars) {
      final tw = 0.3 + 0.7 * (0.5 + 0.5 * math.sin(t * s.speed * 4 + s.phase));
      final p = Offset(s.x * size.width, s.y * size.height);
      star.color = Colors.white.withValues(alpha: tw * 0.9 * intensity);
      if (s.sparkle) {
        _sparkle(canvas, p, 3.5 + 2.5 * tw, star);
      } else {
        canvas.drawCircle(p, s.r, star);
      }
    }

    // Full moon
    if (moon) {
      final mc = Offset(size.width * 0.13, size.height * 0.085);
      final mr = size.width * 0.075;
      final pulse = 0.85 + 0.15 * math.sin(t * 3);
      canvas.drawCircle(
        mc,
        mr * 3.2,
        Paint()
          ..shader = RadialGradient(colors: [
            Colors.white.withValues(alpha: 0.28 * pulse * intensity),
            Colors.white.withValues(alpha: 0),
          ]).createShader(Rect.fromCircle(center: mc, radius: mr * 3.2)),
      );
      canvas.drawCircle(
        mc,
        mr,
        Paint()
          ..shader = const RadialGradient(
            center: Alignment(-0.3, -0.3),
            colors: [Colors.white, Color(0xFFE3E8FF)],
          ).createShader(Rect.fromCircle(center: mc, radius: mr)),
      );
      final crater = Paint()..color = const Color(0xFFCBD3FA).withValues(alpha: 0.6);
      canvas.drawCircle(mc + Offset(mr * 0.3, -mr * 0.2), mr * 0.18, crater);
      canvas.drawCircle(mc + Offset(-mr * 0.35, mr * 0.3), mr * 0.12, crater);
      canvas.drawCircle(mc + Offset(mr * 0.1, mr * 0.45), mr * 0.08, crater);
    }

    // Shooting star roughly every 13 s
    final p = (v * 3) % 1;
    if (p < 0.05) {
      final k = Curves.easeOut.transform(p / 0.05);
      final start = Offset(size.width * 0.95, size.height * 0.12);
      final dir = Offset(-size.width * 0.5, size.height * 0.18);
      final head = start + dir * k;
      final tail = head - dir * 0.3;
      canvas.drawLine(
        tail,
        head,
        Paint()
          ..strokeWidth = 2
          ..strokeCap = StrokeCap.round
          ..shader = LinearGradient(colors: [
            Colors.white.withValues(alpha: 0),
            Colors.white.withValues(alpha: 0.95 * (1 - k)),
          ]).createShader(Rect.fromPoints(tail, head)),
      );
    }

    // Clouds along the bottom (two parallax layers)
    if (clouds) {
      final top = size.height * (1 - cloudHeight);
      paintCloudBank(canvas, size, top, v, 0.10 * intensity, 1, 1.0);
      paintCloudBank(canvas, size, top + size.height * cloudHeight * 0.35, v, 0.20 * intensity, -2, 1.25);
    }
  }

  void _sparkle(Canvas canvas, Offset c, double r, Paint paint) {
    final path = Path()
      ..moveTo(c.dx, c.dy - r)
      ..quadraticBezierTo(c.dx, c.dy, c.dx + r, c.dy)
      ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy + r)
      ..quadraticBezierTo(c.dx, c.dy, c.dx - r, c.dy)
      ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy - r)
      ..close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _SkyPainter old) => false;
}

/// Draws a seamless, horizontally drifting row of puffy clouds.
/// [direction] is how many screen widths the layer moves per animation loop.
void paintCloudBank(Canvas canvas, Size size, double top, double progress, double alpha, int direction, double scale) {
  final w = size.width;
  final offset = (progress * direction * w) % w;
  final paint = Paint()
    ..shader = LinearGradient(
      colors: [AppColors.cloud.withValues(alpha: alpha * 1.3), AppColors.cloud.withValues(alpha: alpha * 0.6)],
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
    ).createShader(Rect.fromLTWH(0, top, w, size.height - top));

  final path = Path();
  for (var copy = -1; copy <= 1; copy++) {
    final dx = offset + copy * w;
    const puffs = [
      (0.00, 0.55, 0.16),
      (0.13, 0.35, 0.20),
      (0.30, 0.50, 0.15),
      (0.45, 0.30, 0.22),
      (0.63, 0.52, 0.16),
      (0.78, 0.38, 0.19),
      (0.93, 0.55, 0.15),
    ];
    for (final (x, y, r) in puffs) {
      path.addOval(Rect.fromCircle(
        center: Offset(dx + x * w, top + y * (size.height - top) * 0.5),
        radius: r * w * 0.55 * scale,
      ));
    }
    path.addRect(Rect.fromLTWH(dx, top + (size.height - top) * 0.3, w, size.height));
  }
  canvas.drawPath(path, paint);
}
