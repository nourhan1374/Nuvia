import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/scheduler.dart';

import '../theme/app_colors.dart';

/// Illustrated sleeper lying on the NUVIA smart mattress (no pillow), floating
/// on a cloud. The blanket rises and falls at the live breathing rate, a small
/// heart glows at the live heart rate, "z z z" drift up, and the five sensor
/// nodes inside the mattress pulse as data is sent.
class MattressScene extends StatefulWidget {
  const MattressScene({
    super.key,
    this.breathsPerMin = 15,
    this.heartRate = 62,
    this.active = true,
    this.showSensors = true,
  });

  final double breathsPerMin;
  final double heartRate;
  final bool active;
  final bool showSensors;

  @override
  State<MattressScene> createState() => _MattressSceneState();
}

class _SceneClock extends ChangeNotifier {
  double time = 0, breath = 0, beat = 0;
  void advance(double dt, double rr, double hr) {
    time += dt;
    breath += dt * rr / 60;
    beat += dt * hr / 60;
    notifyListeners();
  }
}

class _MattressSceneState extends State<MattressScene> with SingleTickerProviderStateMixin {
  final _clock = _SceneClock();
  late final Ticker _ticker;
  Duration _last = Duration.zero;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker((e) {
      final dt = ((e - _last).inMicroseconds / 1e6).clamp(0.0, 0.1).toDouble();
      _last = e;
      _clock.advance(dt, widget.active ? widget.breathsPerMin : 8, widget.active ? widget.heartRate : 50);
    })
      ..start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 1.55,
      child: RepaintBoundary(
        child: CustomPaint(painter: _ScenePainter(_clock, widget.active, widget.showSensors)),
      ),
    );
  }
}

class _ScenePainter extends CustomPainter {
  _ScenePainter(this.clock, this.active, this.showSensors) : super(repaint: clock);
  final _SceneClock clock;
  final bool active;
  final bool showSensors;

  static const sensorColors = [AppColors.adxl, AppColors.fsr, AppColors.mic, AppColors.sht, AppColors.sgp];

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    Offset p(double x, double y) => Offset(x * w, y * h);
    final time = clock.time;
    final bob = math.sin(time * 0.8) * h * 0.012; // whole scene floats gently
    canvas.save();
    canvas.translate(0, bob);

    // ── Cloud under the mattress
    final cloud = Path();
    const puffs = [(0.12, 0.84, 0.10), (0.27, 0.80, 0.13), (0.45, 0.83, 0.12), (0.62, 0.79, 0.14), (0.80, 0.83, 0.11), (0.92, 0.86, 0.08)];
    for (final (x, y, r) in puffs) {
      cloud.addOval(Rect.fromCircle(center: p(x, y), radius: r * w * 0.6));
    }
    cloud.addRRect(RRect.fromRectAndRadius(Rect.fromLTRB(0.06 * w, 0.82 * h, 0.95 * w, 0.95 * h), Radius.circular(h * 0.06)));
    canvas.drawPath(
      cloud,
      Paint()
        ..shader = LinearGradient(
          colors: [Colors.white.withValues(alpha: 0.85), AppColors.cloud.withValues(alpha: 0.35)],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ).createShader(Rect.fromLTWH(0, 0.7 * h, w, 0.3 * h)),
    );

    // ── Mattress
    final mattress = RRect.fromRectAndRadius(Rect.fromLTRB(0.08 * w, 0.56 * h, 0.92 * w, 0.78 * h), Radius.circular(h * 0.06));
    canvas.drawRRect(
      mattress.shift(Offset(0, h * 0.02)),
      Paint()
        ..color = AppColors.bgDeep.withValues(alpha: 0.35)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
    );
    canvas.drawRRect(
      mattress,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFFB4C0FF), Color(0xFF7584F5)],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ).createShader(mattress.outerRect),
    );
    // top comfort layer
    final topLayer = RRect.fromRectAndCorners(
      Rect.fromLTRB(0.08 * w, 0.56 * h, 0.92 * w, 0.62 * h),
      topLeft: Radius.circular(h * 0.06),
      topRight: Radius.circular(h * 0.06),
    );
    canvas.drawRRect(topLayer, Paint()..color = Colors.white.withValues(alpha: 0.35));
    // quilting stitches
    final stitch = Paint()
      ..color = Colors.white.withValues(alpha: 0.35)
      ..strokeWidth = 1.2
      ..strokeCap = StrokeCap.round;
    for (var i = 1; i < 12; i++) {
      final x = (0.08 + i * 0.07) * w;
      canvas.drawLine(Offset(x, 0.645 * h), Offset(x, 0.665 * h), stitch);
    }

    // sensor layer: five nodes pulsing in sequence with signal arcs
    if (showSensors) {
      final y = 0.715 * h;
      canvas.drawLine(
        Offset(0.14 * w, y),
        Offset(0.86 * w, y),
        Paint()
          ..color = Colors.white.withValues(alpha: 0.25)
          ..strokeWidth = 1.5,
      );
      for (var i = 0; i < 5; i++) {
        final x = (0.18 + i * 0.16) * w;
        final ph = (time * 0.7 - i * 0.18) % 1;
        final glow = active ? math.max(0.0, 1 - ph * 3) : 0.0;
        final c = Offset(x, y);
        canvas.drawCircle(c, 7 + 6 * glow, Paint()..color = sensorColors[i].withValues(alpha: 0.35 * glow));
        canvas.drawCircle(c, 4.5, Paint()..color = sensorColors[i]);
        canvas.drawCircle(c, 4.5, Paint()
          ..style = PaintingStyle.stroke
          ..color = Colors.white.withValues(alpha: 0.8));
        if (active) {
          // rising signal arc
          final rise = ph;
          if (rise < 0.6) {
            final ay = y - rise * h * 0.5;
            canvas.drawArc(
              Rect.fromCircle(center: Offset(x, ay), radius: 6 + rise * 10),
              math.pi * 1.15,
              math.pi * 0.7,
              false,
              Paint()
                ..style = PaintingStyle.stroke
                ..strokeWidth = 1.6
                ..strokeCap = StrokeCap.round
                ..color = sensorColors[i].withValues(alpha: (0.6 - rise) * 1.3),
            );
          }
        }
      }
    }

    // ── Sleeper (head directly on the mattress — no pillow)
    final breath = active ? 0.5 - 0.5 * math.cos(clock.breath * math.pi * 2) : 0.3;
    final head = p(0.2, 0.47);
    final hr = 0.062 * w;

    // hair back
    canvas.drawCircle(head + Offset(-hr * 0.15, -hr * 0.05), hr * 1.05, Paint()..color = const Color(0xFF2B2466));
    // face
    canvas.drawCircle(head, hr * 0.9, Paint()..color = const Color(0xFFF7CDB0));
    // fringe
    final fringe = Path()
      ..moveTo(head.dx - hr * 0.95, head.dy - hr * 0.1)
      ..quadraticBezierTo(head.dx - hr * 0.2, head.dy - hr * 1.5, head.dx + hr * 0.85, head.dy - hr * 0.35)
      ..quadraticBezierTo(head.dx + hr * 0.1, head.dy - hr * 0.55, head.dx - hr * 0.95, head.dy - hr * 0.1)
      ..close();
    canvas.drawPath(fringe, Paint()..color = const Color(0xFF2B2466));
    // closed eye + blush
    canvas.drawArc(
      Rect.fromCenter(center: head + Offset(hr * 0.35, hr * 0.05), width: hr * 0.42, height: hr * 0.28),
      0.15,
      math.pi - 0.3,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round
        ..color = const Color(0xFF3B2F6E),
    );
    canvas.drawCircle(head + Offset(hr * 0.5, hr * 0.42), hr * 0.14, Paint()..color = AppColors.pink.withValues(alpha: 0.55));

    // blanket
    final chestY = 0.40 - 0.028 * breath;
    final blanket = Path()
      ..moveTo(0.25 * w, 0.565 * h)
      ..cubicTo(0.26 * w, 0.46 * h, 0.30 * w, chestY * h, 0.38 * w, chestY * h)
      ..cubicTo(0.47 * w, chestY * h, 0.50 * w, (0.46 - 0.012 * breath) * h, 0.58 * w, 0.46 * h)
      ..cubicTo(0.66 * w, 0.46 * h, 0.68 * w, 0.42 * h, 0.75 * w, 0.42 * h)
      ..cubicTo(0.82 * w, 0.42 * h, 0.86 * w, 0.46 * h, 0.88 * w, 0.565 * h)
      ..close();
    canvas.drawPath(
      blanket,
      Paint()
        ..shader = const LinearGradient(
          colors: [AppColors.lilac, Color(0xFF8C7BF0), AppColors.pink],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ).createShader(Rect.fromLTRB(0.25 * w, 0.38 * h, 0.88 * w, 0.57 * h)),
    );
    // blanket fold near the neck
    canvas.drawPath(
      Path()
        ..moveTo(0.25 * w, 0.565 * h)
        ..cubicTo(0.26 * w, 0.48 * h, 0.29 * w, (chestY + 0.03) * h, 0.33 * w, (chestY + 0.02) * h)
        ..lineTo(0.31 * w, 0.565 * h)
        ..close(),
      Paint()..color = Colors.white.withValues(alpha: 0.25),
    );
    // little stars printed on the blanket
    final dot = Paint()..color = Colors.white.withValues(alpha: 0.7);
    for (final (x, y) in const [(0.42, 0.48), (0.52, 0.52), (0.64, 0.5), (0.74, 0.47), (0.8, 0.53), (0.36, 0.52)]) {
      canvas.drawCircle(p(x, y + (x < 0.5 ? -0.01 * breath : 0)), 2, dot);
    }
    // hand resting on the blanket
    canvas.drawOval(
      Rect.fromCenter(center: p(0.44, chestY + 0.045), width: 0.05 * w, height: 0.032 * w),
      Paint()..color = const Color(0xFFF7CDB0),
    );

    // heart on the chest, beating with the live heart rate
    if (active) {
      final bp = clock.beat - clock.beat.floorToDouble();
      final s = 1 + 0.35 * math.exp(-bp * 9);
      final hc = p(0.37, chestY - 0.07);
      canvas.drawCircle(hc, 9 * s, Paint()..color = AppColors.coral.withValues(alpha: 0.25 * (s - 1) * 3));
      _heart(canvas, hc, 6.5 * s, Paint()..color = AppColors.coral);
    }

    // ── Floating z z z
    for (var i = 0; i < 3; i++) {
      final k = ((time * 0.35) + i / 3) % 1;
      final o = head + Offset(hr * 0.6 + k * w * 0.1, -hr * 1.2 - k * h * 0.28);
      final tp = TextPainter(
        text: TextSpan(
          text: 'z',
          style: TextStyle(
            fontSize: 12 + k * 14,
            fontWeight: FontWeight.w800,
            color: Colors.white.withValues(alpha: (active ? 0.9 : 0.4) * math.sin(k * math.pi)),
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, o);
    }

    canvas.restore();
  }

  void _heart(Canvas canvas, Offset c, double s, Paint paint) {
    final path = Path()
      ..moveTo(c.dx, c.dy + s * 0.9)
      ..cubicTo(c.dx - s * 1.6, c.dy - s * 0.1, c.dx - s * 0.7, c.dy - s * 1.3, c.dx, c.dy - s * 0.45)
      ..cubicTo(c.dx + s * 0.7, c.dy - s * 1.3, c.dx + s * 1.6, c.dy - s * 0.1, c.dx, c.dy + s * 0.9)
      ..close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _ScenePainter old) => old.active != active || old.showSensors != showSensors;
}
