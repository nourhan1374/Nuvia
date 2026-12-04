import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/scheduler.dart';

import '../theme/app_colors.dart';

/// The royal-blue night sky used behind every screen: still stars and
/// four-point sparkles, with two layers of soft clouds drifting slowly along
/// the bottom. The clouds stop when the phone's "reduce motion" setting is on.
class StarfieldBackground extends StatefulWidget {
  const StarfieldBackground({
    super.key,
    required this.child,
    this.starCount = 90,
    this.intensity = 1,
    this.showClouds = true,
    this.cloudHeight = 0.24,
    this.animate = true,
  });

  final Widget child;
  final int starCount;
  final double intensity;
  final bool showClouds;
  final double cloudHeight; // fraction of the screen covered by clouds

  /// False for a still sky. Used on the data-heavy doctor screens: on the web
  /// every sky frame redraws the whole screen, charts and text included.
  final bool animate;

  @override
  State<StarfieldBackground> createState() => _StarfieldBackgroundState();
}

class _Star {
  _Star(this.x, this.y, this.r, this.glow, this.sparkle);
  final double x, y, r;
  final double glow; // fixed brightness, 0.3..1
  final bool sparkle;
}

class _StarfieldBackgroundState extends State<StarfieldBackground> with SingleTickerProviderStateMixin {
  static const _loopMs = 40000; // one full drift of the clouds
  static const _frameMs = 50; // clouds move slowly, so 20 frames a second is plenty

  final _progress = ValueNotifier<double>(0); // 0..1 through the cloud loop
  late final Ticker _ticker = createTicker(_onTick); // muted by Flutter when hidden or in background
  int _lastPaintMs = -_frameMs;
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
        0.3 + 0.7 * rnd.nextDouble(),
        i % 11 == 0,
      ),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    // Still when reduce motion is on, when there are no clouds to drift, or when
    // the screen asks for a still sky (the data-heavy doctor screens).
    final animate = widget.animate && widget.showClouds && !reduceMotion;
    if (!animate) {
      if (_ticker.isActive) _ticker.stop();
    } else if (!_ticker.isActive) {
      _lastPaintMs = -_frameMs;
      _ticker.start();
    }
  }

  void _onTick(Duration elapsed) {
    final ms = elapsed.inMilliseconds;
    if (ms - _lastPaintMs < _frameMs) return;
    _lastPaintMs = ms;
    _progress.value = (ms % _loopMs) / _loopMs;
  }

  @override
  void dispose() {
    _ticker.dispose();
    _progress.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        const DecoratedBox(decoration: BoxDecoration(gradient: AppColors.night)),
        // Stars are painted once; only the cloud layer repaints.
        RepaintBoundary(child: CustomPaint(painter: _StarsPainter(_stars, widget.intensity))),
        if (widget.showClouds)
          RepaintBoundary(
            child: CustomPaint(painter: _CloudsPainter(_progress, widget.intensity, widget.cloudHeight)),
          ),
        widget.child,
      ],
    );
  }
}

class _StarsPainter extends CustomPainter {
  _StarsPainter(this.stars, this.intensity);

  final List<_Star> stars;
  final double intensity;

  @override
  void paint(Canvas canvas, Size size) {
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

    final star = Paint();
    for (final s in stars) {
      final p = Offset(s.x * size.width, s.y * size.height);
      star.color = Colors.white.withValues(alpha: s.glow * 0.9 * intensity);
      if (s.sparkle) {
        _sparkle(canvas, p, 3.5 + 2.5 * s.glow, star);
      } else {
        canvas.drawCircle(p, s.r, star);
      }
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
  bool shouldRepaint(covariant _StarsPainter old) => old.stars != stars || old.intensity != intensity;
}

class _CloudsPainter extends CustomPainter {
  _CloudsPainter(this.anim, this.intensity, this.cloudHeight) : super(repaint: anim);

  final ValueNotifier<double> anim;
  final double intensity;
  final double cloudHeight;

  @override
  void paint(Canvas canvas, Size size) {
    final v = anim.value;
    final top = size.height * (1 - cloudHeight);
    paintCloudBank(canvas, size, top, v, 0.10 * intensity, 1, 1.0);
    paintCloudBank(canvas, size, top + size.height * cloudHeight * 0.35, v, 0.20 * intensity, -2, 1.25);
  }

  @override
  bool shouldRepaint(covariant _CloudsPainter old) => old.intensity != intensity || old.cloudHeight != cloudHeight;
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
