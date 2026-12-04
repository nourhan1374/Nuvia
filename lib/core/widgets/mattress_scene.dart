import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'motion.dart';

import '../theme/app_colors.dart';

/// Flat illustration of a sleeper curled on her side on the NUVIA smart
/// mattress, hands tucked under her cheek, resting on a soft cloud. The duvet
/// and shoulder rise and fall at the live breathing rate, "z z z" drift up, a
/// light runs along the sensor strip inside the mattress and the controller LED
/// shows its state (mint while streaming, blinking blue while idle / ready to
/// pair). [heartRate] is kept for callers but no longer drawn.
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

class _MattressSceneState extends State<MattressScene> {
  final _clock = _SceneClock();
  bool _running = false;
  double? _last;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Breathing and heartbeat follow the shared 20 fps clock; the scene stands
    // still with "reduce motion" on or while the screen is hidden.
    final on = ambientMotionAllowed(context);
    if (on == _running) return;
    _running = on;
    _last = null;
    on ? AmbientClock.instance.subscribe(_onClock) : AmbientClock.instance.unsubscribe(_onClock);
  }

  void _onClock() {
    final now = AmbientClock.instance.seconds;
    final dt = _last == null ? 0.0 : (now - _last!).clamp(0.0, 0.1).toDouble();
    _last = now;
    _clock.advance(dt, widget.active ? widget.breathsPerMin : 8, widget.active ? widget.heartRate : 50);
  }

  @override
  void dispose() {
    if (_running) AmbientClock.instance.unsubscribe(_onClock);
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

  // Flat palette: solid colours only, no gradients, blurs or outlines.
  static const sensorColors = [AppColors.adxl, AppColors.fsr, AppColors.mic, AppColors.sht, AppColors.sgp];
  static const _mattress = Color(0xFF8D9AF8);
  static const _mattressTop = Color(0xFFE6EAFF);
  static const _mattressBase = Color(0xFF7682EE);
  static const _cloudFront = Color(0xFFE3E7FF);
  static const _pillow = Color(0xFFF5F6FF);
  static const _pillowShade = Color(0xFFDFE3FF);
  static const _hair = Color(0xFF2E1F4F);
  static const _skin = Color(0xFFF7CDB0);
  static const _skinShade = Color(0xFFEBB596);
  static const _pj = Color(0xFFE8DEFF);
  static const _pjSleeve = Color(0xFFD6C7FF);
  static const _ink = Color(0xFF3B2F6E);
  static const _mouth = Color(0xFFC46A7A);
  static const _duvet = Color(0xFFA48FF7);
  static const _duvetSide = Color(0xFF8F7BF0);
  static const _duvetCuff = Color(0xFFBCADFF);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    Offset p(double x, double y) => Offset(x * w, y * h);
    Paint solid(Color c) => Paint()..color = c;
    final time = clock.time;
    canvas.save();
    canvas.translate(0, math.sin(time * 0.8) * h * 0.01); // the whole scene floats gently

    // ── Cloud: a soft back layer behind the mattress
    _cloud(
      canvas, size,
      const [0.03, 0.76, 0.97, 0.905],
      const [(0.10, 0.82, 0.075), (0.24, 0.79, 0.10), (0.76, 0.79, 0.10), (0.90, 0.82, 0.075)],
      AppColors.lavender.withValues(alpha: 0.3),
    );

    // ── Mattress: three flat bands
    const ml = 0.07, mr = 0.93, mt = 0.555, mb = 0.79;
    canvas.save();
    canvas.clipRRect(RRect.fromLTRBR(ml * w, mt * h, mr * w, mb * h, Radius.circular(0.07 * h)));
    canvas.drawRect(Rect.fromLTRB(ml * w, mt * h, mr * w, mb * h), solid(_mattress));
    canvas.drawRect(Rect.fromLTRB(ml * w, mt * h, mr * w, 0.605 * h), solid(_mattressTop)); // sleeping surface
    canvas.drawRect(Rect.fromLTRB(ml * w, 0.75 * h, mr * w, mb * h), solid(_mattressBase)); // base
    canvas.restore();

    // sensor strip: five nodes with a small light running along it
    if (showSensors) {
      final y = 0.705 * h, x0 = 0.14 * w, x1 = 0.84 * w;
      canvas.drawRRect(
        RRect.fromLTRBR(x0 - 7, y - 5, x1 + 7, y + 5, const Radius.circular(5)),
        solid(Colors.white.withValues(alpha: 0.18)),
      );
      if (active) {
        final px = x0 + (x1 - x0) * ((time * 0.45) % 1);
        canvas.drawRRect(
          RRect.fromLTRBR(px - 9, y - 2, px + 9, y + 2, const Radius.circular(2)),
          solid(Colors.white.withValues(alpha: 0.7)),
        );
      }
      for (var i = 0; i < 5; i++) {
        final c = Offset(x0 + (x1 - x0) * i / 4, y);
        final ph = (time * 0.45 - i / 4) % 1;
        final glow = active ? math.max(0.0, 1 - ph * 4) : 0.0;
        canvas.drawCircle(c, 6 + 6 * glow, solid(sensorColors[i].withValues(alpha: 0.3 * glow)));
        canvas.drawCircle(c, 5, solid(Colors.white));
        canvas.drawCircle(c, 3.6, solid(sensorColors[i]));
      }
      // controller LED: steady mint while streaming, blinking blue when idle
      final blink = active ? 1.0 : 0.3 + 0.7 * (0.5 + 0.5 * math.sin(time * 6));
      canvas.drawCircle(p(0.885, 0.705), 3, solid((active ? AppColors.mint : AppColors.sky).withValues(alpha: blink)));
    }

    // ── Cloud: solid front layer hugging the base
    _cloud(
      canvas, size,
      const [0.06, 0.845, 0.94, 0.94],
      const [
        (0.12, 0.875, 0.065), (0.21, 0.855, 0.085), (0.31, 0.862, 0.08), (0.41, 0.85, 0.09), (0.51, 0.862, 0.08),
        (0.61, 0.85, 0.09), (0.71, 0.862, 0.08), (0.80, 0.855, 0.085), (0.89, 0.875, 0.065),
      ],
      _cloudFront,
    );

    // ── Pillow: two flat tones
    const pl = 0.085, pr = 0.30, pt = 0.47, pb = 0.59;
    final pillow = Path()
      ..moveTo((pl + 0.02) * w, pb * h)
      ..cubicTo((pl - 0.012) * w, pb * h, (pl - 0.006) * w, (pt + 0.01) * h, (pl + 0.03) * w, pt * h)
      ..cubicTo((pl + 0.08) * w, (pt - 0.014) * h, (pr - 0.08) * w, (pt - 0.014) * h, (pr - 0.03) * w, pt * h)
      ..cubicTo((pr + 0.006) * w, (pt + 0.01) * h, (pr + 0.012) * w, pb * h, (pr - 0.02) * w, pb * h)
      ..close();
    canvas.drawPath(pillow, solid(_pillow));
    canvas.save();
    canvas.clipPath(pillow);
    canvas.drawOval(Rect.fromCenter(center: p(0.19, 0.62), width: 0.26 * w, height: 0.1 * h), solid(_pillowShade));
    canvas.restore();

    // ── Sleeper: on her side, facing us, hands under her cheek
    final breath = active ? 0.5 - 0.5 * math.cos(clock.breath * math.pi * 2) : 0.3;
    final head = p(0.205, 0.445);
    final fr = 0.05 * w; // face radius: every face detail is measured in it
    const tilt = -0.55; // head resting on its side, crown towards the pillow
    Offset f(double u, double v) => Offset(u * fr, v * fr);
    double lw(double k) => math.max(1.0, fr * k);

    // hair spread over the pillow
    canvas.save();
    canvas.translate(head.dx, head.dy);
    canvas.rotate(tilt);
    canvas.drawCircle(f(-0.05, -0.12), 1.13 * fr, solid(_hair));
    final spread = _start(f(-0.5, -0.95));
    _cubic(spread, f(-1.4, -1.05), f(-2.15, -0.35), f(-2.0, 0.3));
    _cubic(spread, f(-1.9, 0.85), f(-1.35, 1.2), f(-0.75, 1.0));
    spread
      ..lineTo(f(-0.3, 0.2).dx, f(-0.3, 0.2).dy)
      ..close();
    canvas.drawPath(spread, solid(_hair));
    canvas.restore();

    // shoulder in a pyjama top, the sleeve in a second tone
    final sh = -0.008 * breath;
    canvas.drawPath(
      Path()
        ..moveTo(0.248 * w, 0.54 * h)
        ..cubicTo(0.252 * w, (0.478 + sh) * h, 0.278 * w, (0.442 + sh) * h, 0.315 * w, (0.442 + sh) * h)
        ..cubicTo(0.345 * w, (0.442 + sh) * h, 0.365 * w, (0.462 + sh) * h, 0.37 * w, 0.495 * h)
        ..lineTo(0.37 * w, 0.57 * h)
        ..lineTo(0.262 * w, 0.57 * h)
        ..close(),
      solid(_pj),
    );
    canvas.drawPath(
      Path()
        ..moveTo(0.287 * w, (0.449 + sh) * h)
        ..cubicTo(0.30 * w, (0.443 + sh) * h, 0.33 * w, (0.44 + sh) * h, 0.35 * w, (0.452 + sh) * h)
        ..cubicTo(0.362 * w, 0.47 * h, 0.364 * w, 0.49 * h, 0.358 * w, 0.508 * h)
        ..quadraticBezierTo(0.33 * w, 0.5 * h, 0.298 * w, 0.515 * h)
        ..quadraticBezierTo(0.302 * w, 0.48 * h, 0.287 * w, (0.449 + sh) * h)
        ..close(),
      solid(_pjSleeve),
    );

    // hands pressed together under the cheek, forearm behind them
    Path hand(double dx, double dy) => Path()
      ..moveTo((0.25 + dx) * w, (0.521 + dy) * h)
      ..quadraticBezierTo((0.205 + dx) * w, (0.511 + dy) * h, (0.176 + dx) * w, (0.517 + dy) * h)
      ..cubicTo((0.156 + dx) * w, (0.52 + dy) * h, (0.156 + dx) * w, (0.54 + dy) * h, (0.176 + dx) * w, (0.541 + dy) * h)
      ..quadraticBezierTo((0.212 + dx) * w, (0.548 + dy) * h, (0.25 + dx) * w, (0.551 + dy) * h)
      ..close();
    canvas.drawPath(hand(-0.006, 0.014), solid(_skinShade));
    canvas.drawLine(
      p(0.25, 0.556),
      p(0.33, 0.576),
      Paint()
        ..color = _skin
        ..strokeWidth = 0.028 * h
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawPath(hand(0, 0), solid(_skin));

    // face
    canvas.save();
    canvas.translate(head.dx, head.dy);
    canvas.rotate(tilt);
    final face = _start(f(0, -0.98));
    _cubic(face, f(0.55, -0.98), f(0.9, -0.6), f(0.9, -0.05));
    _cubic(face, f(0.9, 0.5), f(0.5, 1.02), f(0, 1.04));
    _cubic(face, f(-0.5, 1.02), f(-0.9, 0.5), f(-0.9, -0.05));
    _cubic(face, f(-0.9, -0.6), f(-0.55, -0.98), f(0, -0.98));
    canvas.drawPath(face..close(), solid(_skin));
    for (final u in const [-0.55, 0.55]) {
      canvas.drawOval(
        Rect.fromCenter(center: f(u, 0.45), width: 0.36 * fr, height: 0.22 * fr),
        solid(AppColors.pink.withValues(alpha: 0.55)),
      );
    }
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..color = _ink;
    for (final side in const [-1.0, 1.0]) {
      final eye = f(side * 0.37, 0.1);
      final ex = 0.2 * fr, ey = 0.11 * fr;
      line.strokeWidth = lw(0.08);
      canvas.drawArc(Rect.fromCenter(center: eye, width: ex * 2, height: ey * 2), 0.15, math.pi - 0.3, false, line);
      // one lash at the outer corner
      line.strokeWidth = lw(0.055);
      final a = side > 0 ? 0.45 : math.pi - 0.45;
      final dir = Offset(math.cos(a), math.sin(a));
      final s0 = eye + Offset(dir.dx * ex, dir.dy * ey);
      canvas.drawLine(s0, s0 + dir * (0.13 * fr), line);
    }
    line
      ..color = _mouth
      ..strokeWidth = lw(0.065);
    canvas.drawArc(Rect.fromCenter(center: f(0.02, 0.64), width: 0.24 * fr, height: 0.1 * fr), 0.25, math.pi - 0.5, false, line);
    // smooth side-parted fringe
    final fringe = _start(f(-0.93, 0.18));
    _cubic(fringe, f(-1.02, -0.7), f(-0.5, -1.2), f(0.15, -1.13));
    _cubic(fringe, f(0.78, -1.08), f(1.04, -0.6), f(0.98, 0.0));
    _cubic(fringe, f(0.99, 0.35), f(0.92, 0.66), f(0.76, 0.84));
    _cubic(fringe, f(0.8, 0.42), f(0.74, 0.0), f(0.6, -0.3));
    _cubic(fringe, f(0.34, -0.52), f(0.0, -0.56), f(-0.38, -0.48));
    _cubic(fringe, f(-0.68, -0.42), f(-0.84, -0.14), f(-0.93, 0.18));
    canvas.drawPath(fringe..close(), solid(_hair));
    canvas.restore();

    // ── Duvet: smooth contour over her body, then down the mattress side
    final chest = -0.012 * breath;
    final duvet = Path()
      ..moveTo(0.285 * w, 0.59 * h)
      ..cubicTo(0.29 * w, 0.535 * h, 0.31 * w, (0.49 + chest) * h, 0.36 * w, (0.478 + chest) * h)
      ..cubicTo(0.42 * w, (0.468 + chest) * h, 0.47 * w, 0.472 * h, 0.53 * w, 0.465 * h)
      ..cubicTo(0.58 * w, 0.458 * h, 0.6 * w, 0.40 * h, 0.66 * w, 0.40 * h) // hip
      ..cubicTo(0.72 * w, 0.40 * h, 0.75 * w, 0.445 * h, 0.80 * w, 0.448 * h) // knees
      ..cubicTo(0.86 * w, 0.45 * h, 0.88 * w, 0.425 * h, 0.91 * w, 0.432 * h) // feet
      ..cubicTo(0.94 * w, 0.44 * h, 0.945 * w, 0.52 * h, 0.945 * w, 0.575 * h)
      ..lineTo(0.945 * w, 0.635 * h)
      ..cubicTo(0.80 * w, 0.665 * h, 0.66 * w, 0.635 * h, 0.52 * w, 0.655 * h) // soft hem
      ..cubicTo(0.42 * w, 0.668 * h, 0.33 * w, 0.645 * h, 0.27 * w, 0.655 * h)
      ..lineTo(0.27 * w, 0.61 * h)
      ..close();
    canvas.drawPath(duvet, solid(_duvet));
    canvas.save();
    canvas.clipPath(duvet);
    canvas.drawRect(Rect.fromLTRB(0, 0.6 * h, w, h), solid(_duvetSide)); // the part over the edge
    canvas.restore();
    // folded cuff along the top edge
    canvas.drawPath(
      Path()
        ..moveTo(0.285 * w, 0.59 * h)
        ..cubicTo(0.29 * w, 0.535 * h, 0.31 * w, (0.49 + chest) * h, 0.36 * w, (0.478 + chest) * h)
        ..cubicTo(0.42 * w, (0.468 + chest) * h, 0.46 * w, 0.472 * h, 0.5 * w, 0.468 * h)
        ..quadraticBezierTo(0.43 * w, (0.505 + chest) * h, 0.335 * w, (0.53 + chest) * h)
        ..lineTo(0.315 * w, 0.6 * h)
        ..close(),
      solid(_duvetCuff),
    );
    // a few printed stars
    final star = solid(Colors.white.withValues(alpha: 0.6));
    for (final (x, y, s) in const [(0.52, 0.53, 3.5), (0.66, 0.47, 3.5), (0.78, 0.53, 3.0), (0.88, 0.5, 3.0), (0.6, 0.63, 2.5), (0.82, 0.625, 2.5)]) {
      _sparkle(canvas, p(x, y), s, star);
    }

    // ── Floating z z z, drawn as strokes (no text layout every frame)
    final zPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    for (var i = 0; i < 3; i++) {
      final k = ((time * 0.3) + i / 3) % 1;
      final zs = 7 + k * 6; // glyph size grows as it rises
      final o = head + Offset(fr * 0.6 + k * w * 0.08, -fr * 1.5 - k * h * 0.22 - zs);
      zPaint
        ..strokeWidth = zs * 0.2
        ..color = Colors.white.withValues(alpha: (active ? 0.85 : 0.45) * math.sin(k * math.pi));
      canvas.drawPath(
        Path()
          ..moveTo(o.dx, o.dy)
          ..lineTo(o.dx + zs * 0.75, o.dy)
          ..lineTo(o.dx, o.dy + zs * 0.85)
          ..lineTo(o.dx + zs * 0.75, o.dy + zs * 0.85),
        zPaint,
      );
    }

    canvas.restore();
  }

  /// A flat-bottomed cloud: a pill-shaped [base] (l, t, r, b as fractions of
  /// the size) with round [puffs] (x, y as fractions, radius as a fraction of
  /// the height so they never poke out below the base).
  void _cloud(Canvas canvas, Size size, List<double> base, List<(double, double, double)> puffs, Color color) {
    final w = size.width, h = size.height;
    final path = Path();
    for (final (x, y, r) in puffs) {
      path.addOval(Rect.fromCircle(center: Offset(x * w, y * h), radius: r * h));
    }
    path.addRRect(RRect.fromLTRBR(base[0] * w, base[1] * h, base[2] * w, base[3] * h, Radius.circular((base[3] - base[1]) * h / 2)));
    canvas.drawPath(path, Paint()..color = color);
  }

  static Path _start(Offset o) => Path()..moveTo(o.dx, o.dy);

  static void _cubic(Path path, Offset c1, Offset c2, Offset end) =>
      path.cubicTo(c1.dx, c1.dy, c2.dx, c2.dy, end.dx, end.dy);

  void _sparkle(Canvas canvas, Offset c, double r, Paint paint) {
    canvas.drawPath(
      Path()
        ..moveTo(c.dx, c.dy - r)
        ..quadraticBezierTo(c.dx, c.dy, c.dx + r, c.dy)
        ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy + r)
        ..quadraticBezierTo(c.dx, c.dy, c.dx - r, c.dy)
        ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy - r)
        ..close(),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant _ScenePainter old) => old.active != active || old.showSensors != showSensors;
}
