import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import 'doctor_data.dart';

// Custom-painted clinical charts for the doctor dashboards. Every chart draws
// itself in once (left to right or bottom to top) and then stays still.

void _chartText(
  Canvas canvas,
  String s,
  Offset o, {
  bool center = false,
  bool alignRight = false,
  Color color = AppColors.textLow,
  double size = 9.5,
  FontWeight weight = FontWeight.w400,
}) {
  final tp = TextPainter(
    text: TextSpan(text: s, style: TextStyle(fontSize: size, color: color, fontWeight: weight)),
    textDirection: TextDirection.ltr,
  )..layout();
  final dx = center
      ? o.dx - tp.width / 2
      : alignRight
          ? o.dx - tp.width
          : o.dx;
  tp.paint(canvas, Offset(dx, o.dy));
}

void _dashedLine(Canvas canvas, Offset a, double toX, Paint paint) {
  for (var x = a.dx; x < toX; x += 8) {
    canvas.drawLine(Offset(x, a.dy), Offset(math.min(x + 4, toX), a.dy), paint);
  }
}

void _dashedPath(Canvas canvas, Path path, Paint paint) {
  for (final m in path.computeMetrics()) {
    var d = 0.0;
    while (d < m.length) {
      canvas.drawPath(m.extractPath(d, math.min(d + 6, m.length)), paint);
      d += 10;
    }
  }
}

/// Which x labels to show so they never crowd (about six per chart).
int _labelStep(int count) => math.max(1, (count / 6).ceil());

// ───────────────────────── Trend chart ─────────────────────────

class TrendSeries {
  const TrendSeries(this.label, this.values, this.color, {this.fill = false, this.dashed = false, this.start = 0});
  final String label;
  final List<double> values; // oldest first
  final Color color;
  final bool fill;
  final bool dashed;

  /// x position of the first value (lets a forecast continue an actual line).
  final int start;
}

class ChartThreshold {
  const ChartThreshold(this.value, this.color, [this.label]);
  final double value;
  final Color color;
  final String? label;
}

/// Line chart with a value axis, day labels, dashed reference lines and an
/// optional min–max band (for example nightly heart-rate range).
class TrendChart extends StatelessWidget {
  const TrendChart({
    super.key,
    required this.series,
    this.labels = const [],
    this.height = 170,
    this.minY,
    this.maxY,
    this.thresholds = const [],
    this.bandLow,
    this.bandHigh,
    this.bandColor = AppColors.lavender,
    this.bandStart = 0,
    this.decimals = 0,
  });

  final List<TrendSeries> series;
  final List<String> labels; // one per value
  final double height;
  final double? minY;
  final double? maxY;
  final List<ChartThreshold> thresholds;
  final List<double>? bandLow;
  final List<double>? bandHigh;
  final Color bandColor;
  final int bandStart; // x position of the first band value
  final int decimals;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 450), // short: while it runs, every chart on screen redraws each frame
      curve: Curves.easeOutCubic,
      builder: (context, t, _) => SizedBox(
        height: height,
        width: double.infinity,
        child: CustomPaint(painter: _TrendPainter(this, t)),
      ),
    );
  }
}

class _TrendPainter extends CustomPainter {
  _TrendPainter(this.c, this.t);
  final TrendChart c;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    var count = 0;
    for (final s in c.series) {
      count = math.max(count, s.start + s.values.length);
    }
    if (count < 2) {
      _chartText(canvas, 'Not enough nights to draw a trend', Offset(size.width / 2, size.height / 2 - 6),
          center: true, size: 11);
      return;
    }

    final all = <double>[
      for (final s in c.series) ...s.values,
      ...?c.bandLow,
      ...?c.bandHigh,
      for (final th in c.thresholds) th.value,
    ];
    var lo = c.minY ?? all.reduce(math.min);
    var hi = c.maxY ?? all.reduce(math.max);
    final pad = (hi - lo).abs() * 0.12 + 1;
    if (c.minY == null) lo -= pad;
    if (c.maxY == null) hi += pad;
    if (hi - lo < 0.001) hi = lo + 1;

    const left = 34.0, right = 6.0, top = 8.0, bottom = 20.0;
    final w = size.width - left - right;
    final h = size.height - top - bottom;
    double xOf(int i) => left + w * i / (count - 1);
    double yOf(double v) => top + h * (1 - (v - lo) / (hi - lo));

    // Grid and value axis.
    final grid = Paint()
      ..color = Colors.white.withValues(alpha: 0.07)
      ..strokeWidth = 1;
    for (var k = 0; k <= 3; k++) {
      final v = lo + (hi - lo) * k / 3;
      final y = yOf(v);
      canvas.drawLine(Offset(left, y), Offset(size.width - right, y), grid);
      _chartText(canvas, v.toStringAsFixed(c.decimals), Offset(0, y - 6));
    }

    // Day labels.
    if (c.labels.length == count) {
      final step = _labelStep(count);
      for (var i = 0; i < count; i += step) {
        _chartText(canvas, c.labels[i], Offset(xOf(i), size.height - 14), center: true);
      }
    }

    // Reference lines.
    for (final th in c.thresholds) {
      if (th.value < lo || th.value > hi) continue;
      final y = yOf(th.value);
      _dashedLine(
        canvas,
        Offset(left, y),
        size.width - right,
        Paint()
          ..color = th.color.withValues(alpha: 0.65)
          ..strokeWidth = 1.2,
      );
      if (th.label != null) {
        _chartText(canvas, th.label!, Offset(size.width - right - 2, y - 13),
            alignRight: true, color: th.color, weight: FontWeight.w600);
      }
    }

    canvas.save();
    canvas.clipRect(Rect.fromLTWH(0, 0, left + w * t + right, size.height));

    // Min–max band.
    final bl = c.bandLow;
    final bh = c.bandHigh;
    final b0 = c.bandStart;
    if (bl != null && bh != null && bl.isNotEmpty && bl.length == bh.length && b0 + bl.length <= count) {
      final band = Path()..moveTo(xOf(b0), yOf(bh[0]));
      for (var i = 1; i < bh.length; i++) {
        band.lineTo(xOf(b0 + i), yOf(bh[i]));
      }
      for (var i = bl.length - 1; i >= 0; i--) {
        band.lineTo(xOf(b0 + i), yOf(bl[i]));
      }
      band.close();
      canvas.drawPath(band, Paint()..color = c.bandColor.withValues(alpha: 0.16));
    }

    // Lines.
    for (final s in c.series) {
      if (s.values.length < 2) continue;
      final pts = <Offset>[
        for (var i = 0; i < s.values.length; i++) Offset(xOf(s.start + i), yOf(s.values[i])),
      ];
      final line = Path()..moveTo(pts.first.dx, pts.first.dy);
      for (var i = 1; i < pts.length; i++) {
        final p0 = pts[i - 1];
        final p1 = pts[i];
        final mx = (p0.dx + p1.dx) / 2;
        line.cubicTo(mx, p0.dy, mx, p1.dy, p1.dx, p1.dy);
      }
      if (s.fill) {
        final fill = Path.from(line)
          ..lineTo(pts.last.dx, top + h)
          ..lineTo(pts.first.dx, top + h)
          ..close();
        canvas.drawPath(
          fill,
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [s.color.withValues(alpha: 0.26), s.color.withValues(alpha: 0)],
            ).createShader(Rect.fromLTWH(0, top, size.width, h)),
        );
      }
      final stroke = Paint()
        ..color = s.color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..strokeCap = StrokeCap.round;
      if (s.dashed) {
        _dashedPath(canvas, line, stroke);
      } else {
        canvas.drawPath(line, stroke);
      }
      final dot = Paint()..color = s.color;
      for (final p in pts) {
        canvas.drawCircle(p, 2.2, dot);
      }
    }
    canvas.restore();

    if (t > 0.95) {
      for (final s in c.series) {
        if (s.values.isEmpty) continue;
        final p = Offset(xOf(s.start + s.values.length - 1), yOf(s.values.last));
        canvas.drawCircle(p, 6.5, Paint()..color = s.color.withValues(alpha: 0.25));
        canvas.drawCircle(p, 3.2, Paint()..color = Colors.white);
      }
    }
  }

  @override
  bool shouldRepaint(_TrendPainter o) => o.t != t || o.c != c;
}

// ───────────────────────── Simple bars ─────────────────────────

/// One bar per night (oldest first) with an optional dashed reference line.
class NightBars extends StatelessWidget {
  const NightBars({
    super.key,
    required this.values,
    required this.color,
    this.labels = const [],
    this.height = 130,
    this.threshold,
    this.decimals = 0,
  });

  final List<double> values;
  final Color color;
  final List<String> labels;
  final double height;
  final ChartThreshold? threshold;
  final int decimals;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 450), // short: while it runs, every chart on screen redraws each frame
      curve: Curves.easeOutCubic,
      builder: (context, t, _) => SizedBox(
        height: height,
        width: double.infinity,
        child: CustomPaint(painter: _NightBarsPainter(this, t)),
      ),
    );
  }
}

class _NightBarsPainter extends CustomPainter {
  _NightBarsPainter(this.c, this.t);
  final NightBars c;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final n = c.values.length;
    if (n == 0) return;
    const left = 30.0, top = 8.0, bottom = 18.0;
    final w = size.width - left;
    final h = size.height - top - bottom;
    var hi = c.values.reduce(math.max);
    final th = c.threshold;
    if (th != null) hi = math.max(hi, th.value);
    hi = hi <= 0 ? 1.0 : hi * 1.15;
    double yOf(double v) => top + h * (1 - v / hi);

    final grid = Paint()
      ..color = Colors.white.withValues(alpha: 0.07)
      ..strokeWidth = 1;
    for (var k = 0; k <= 2; k++) {
      final v = hi * k / 2;
      canvas.drawLine(Offset(left, yOf(v)), Offset(size.width, yOf(v)), grid);
      _chartText(canvas, v.toStringAsFixed(c.decimals), Offset(0, yOf(v) - 6));
    }

    final slot = w / n;
    final bw = math.min(18.0, slot * 0.58);
    final step = _labelStep(n);
    for (var i = 0; i < n; i++) {
      final local = Curves.easeOutCubic.transform((t * 1.4 - i * 0.02).clamp(0.0, 1.0));
      final cx = left + slot * (i + 0.5);
      final col = (th != null && c.values[i] >= th.value) ? th.color : c.color;
      final rect = RRect.fromRectAndCorners(
        Rect.fromLTRB(cx - bw / 2, yOf(c.values[i] * local), cx + bw / 2, top + h),
        topLeft: const Radius.circular(4),
        topRight: const Radius.circular(4),
      );
      canvas.drawRRect(
        rect,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [col.withValues(alpha: 0.95), col.withValues(alpha: 0.35)],
          ).createShader(rect.outerRect),
      );
      if (c.labels.length == n && i % step == 0) {
        _chartText(canvas, c.labels[i], Offset(cx, size.height - 13), center: true);
      }
    }

    if (th != null) {
      final y = yOf(th.value);
      _dashedLine(
        canvas,
        Offset(left, y),
        size.width,
        Paint()
          ..color = th.color.withValues(alpha: 0.7)
          ..strokeWidth = 1.2,
      );
      if (th.label != null) {
        _chartText(canvas, th.label!, Offset(size.width - 2, y - 13),
            alignRight: true, color: th.color, weight: FontWeight.w600);
      }
    }
  }

  @override
  bool shouldRepaint(_NightBarsPainter o) => o.t != t || o.c != c;
}

// ───────────────────────── Sleep stages per night ─────────────────────────

/// 100 % stacked bars: deep · light · REM · awake for each night (oldest first).
class StageBars extends StatelessWidget {
  const StageBars({super.key, required this.nights, this.height = 160});
  final List<PatientNight> nights;
  final double height;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 450), // short: while it runs, every chart on screen redraws each frame
      curve: Curves.easeOutCubic,
      builder: (context, t, _) => SizedBox(
        height: height,
        width: double.infinity,
        child: CustomPaint(painter: _StageBarsPainter(nights, t)),
      ),
    );
  }
}

class _StageBarsPainter extends CustomPainter {
  _StageBarsPainter(this.nights, this.t);
  final List<PatientNight> nights;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final n = nights.length;
    if (n == 0) return;
    const left = 30.0, top = 6.0, bottom = 18.0;
    final w = size.width - left;
    final h = size.height - top - bottom;

    for (final v in [0, 50, 100]) {
      final y = top + h * (1 - v / 100);
      canvas.drawLine(
        Offset(left, y),
        Offset(size.width, y),
        Paint()
          ..color = Colors.white.withValues(alpha: 0.07)
          ..strokeWidth = 1,
      );
      _chartText(canvas, '$v%', Offset(0, y - 6));
    }

    final slot = w / n;
    final bw = math.min(18.0, slot * 0.6);
    final step = _labelStep(n);
    for (var i = 0; i < n; i++) {
      final night = nights[i];
      final cx = left + slot * (i + 0.5);
      final grow = Curves.easeOutCubic.transform((t * 1.4 - i * 0.02).clamp(0.0, 1.0));
      final full = Rect.fromLTRB(cx - bw / 2, top + h * (1 - grow), cx + bw / 2, top + h);
      canvas.save();
      canvas.clipRRect(RRect.fromRectAndRadius(full, const Radius.circular(4)));
      // Bottom to top: deep, light, REM, awake.
      var y = top + h;
      for (final (pct, stage) in [
        (night.deepPct, 3),
        (night.lightPct, 2),
        (night.remPct, 1),
        (night.awakePct, 0),
      ]) {
        final segH = h * pct / 100;
        canvas.drawRect(Rect.fromLTRB(cx - bw / 2, y - segH, cx + bw / 2, y), Paint()..color = kStageColors[stage]);
        y -= segH;
      }
      canvas.restore();
      if (i % step == 0) {
        _chartText(canvas, '${night.date.day}', Offset(cx, size.height - 13), center: true);
      }
    }
  }

  @override
  bool shouldRepaint(_StageBarsPainter o) => o.t != t || o.nights != nights;
}

// ───────────────────────── Sleep window (bedtime → wake) ─────────────────────────

/// Each night as a capsule from lights-out to getting up, on a clock axis.
/// Shows at a glance how regular the schedule is.
class SleepWindowChart extends StatelessWidget {
  const SleepWindowChart({super.key, required this.nights, this.goal = 8, this.height = 200});
  final List<PatientNight> nights; // oldest first
  final double goal;
  final double height;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 450), // short: while it runs, every chart on screen redraws each frame
      curve: Curves.easeOutCubic,
      builder: (context, t, _) => SizedBox(
        height: height,
        width: double.infinity,
        child: CustomPaint(painter: _SleepWindowPainter(nights, goal, t)),
      ),
    );
  }
}

class _SleepWindowPainter extends CustomPainter {
  _SleepWindowPainter(this.nights, this.goal, this.t);
  final List<PatientNight> nights;
  final double goal;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final n = nights.length;
    if (n == 0) return;
    const left = 40.0, top = 8.0, bottom = 18.0;
    final w = size.width - left;
    final h = size.height - top - bottom;

    final firstBed = nights.map((x) => x.bedMin).reduce(math.min);
    final lastWake = nights.map((x) => x.wakeMin).reduce(math.max);
    final lo = ((firstBed - 30) / 60).floor() * 60;
    final hi = ((lastWake + 30) / 60).ceil() * 60;
    final span = math.max(60, hi - lo);
    double yOf(num m) => top + h * (m - lo) / span;

    final grid = Paint()
      ..color = Colors.white.withValues(alpha: 0.07)
      ..strokeWidth = 1;
    final hourStep = span > 720 ? 180 : 120;
    for (var m = lo; m <= hi; m += hourStep) {
      canvas.drawLine(Offset(left, yOf(m)), Offset(size.width, yOf(m)), grid);
      _chartText(canvas, clockFrom18(m), Offset(0, yOf(m) - 6));
    }

    final slot = w / n;
    final bw = math.min(14.0, slot * 0.5);
    final step = _labelStep(n);
    for (var i = 0; i < n; i++) {
      final night = nights[i];
      final cx = left + slot * (i + 0.5);
      final local = Curves.easeOutCubic.transform((t * 1.4 - i * 0.02).clamp(0.0, 1.0));
      final c = night.hours >= goal - 0.5
          ? AppColors.teal
          : night.hours >= goal - 1.5
              ? AppColors.sky
              : AppColors.amber;
      final y0 = yOf(night.bedMin);
      final y1 = y0 + (yOf(night.wakeMin) - y0) * local;
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTRB(cx - bw / 2, y0, cx + bw / 2, y1), Radius.circular(bw / 2)),
        Paint()..color = c.withValues(alpha: 0.85),
      );
      if (i % step == 0) {
        _chartText(canvas, '${night.date.day}', Offset(cx, size.height - 13), center: true);
      }
    }

    // Average lights-out and wake-up lines.
    final avgBed = nights.fold<double>(0, (a, x) => a + x.bedMin) / n;
    final avgWake = nights.fold<double>(0, (a, x) => a + x.wakeMin) / n;
    final line = Paint()
      ..color = Colors.white.withValues(alpha: 0.5)
      ..strokeWidth = 1.1;
    _dashedLine(canvas, Offset(left, yOf(avgBed)), size.width, line);
    _dashedLine(canvas, Offset(left, yOf(avgWake)), size.width, line);
  }

  @override
  bool shouldRepaint(_SleepWindowPainter o) => o.t != t || o.nights != nights;
}

// ───────────────────────── Hypnogram ─────────────────────────

/// Stage timeline for one night: awake at the top, deep sleep at the bottom.
class PatientHypnogram extends StatelessWidget {
  const PatientHypnogram({super.key, required this.night, this.height = 150});
  final PatientNight night;
  final double height;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 450), // short: while it runs, every chart on screen redraws each frame
      curve: Curves.easeOutCubic,
      builder: (context, t, _) => SizedBox(
        height: height,
        width: double.infinity,
        child: CustomPaint(painter: _PatientHypnoPainter(night, t)),
      ),
    );
  }
}

class _PatientHypnoPainter extends CustomPainter {
  _PatientHypnoPainter(this.night, this.t);
  final PatientNight night;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final blocks = night.hypnogram;
    final total = blocks.fold<int>(0, (a, b) => a + b.$2);
    if (total <= 0) return;
    const left = 44.0, top = 4.0, bottom = 18.0;
    final w = size.width - left;
    final h = size.height - top - bottom;
    final rowH = h / 4;
    double yOf(int stage) => top + rowH * stage + rowH / 2;

    for (var s = 0; s < 4; s++) {
      canvas.drawLine(
        Offset(left, yOf(s)),
        Offset(size.width, yOf(s)),
        Paint()
          ..color = Colors.white.withValues(alpha: 0.06)
          ..strokeWidth = 1,
      );
      _chartText(canvas, kStageNames[s], Offset(0, yOf(s) - 6), color: kStageColors[s]);
    }

    // Hour ticks.
    final firstHour = ((night.bedMin / 60).ceil()) * 60;
    for (var m = firstHour; m < night.bedMin + total; m += 120) {
      final x = left + w * (m - night.bedMin) / total;
      _chartText(canvas, clockFrom18(m), Offset(x, size.height - 13), center: true);
    }

    canvas.save();
    canvas.clipRect(Rect.fromLTWH(0, 0, left + w * t, size.height));
    var acc = 0;
    Offset? prev;
    for (final (stage, minutes) in blocks) {
      final x0 = left + w * acc / total;
      final x1 = left + w * (acc + minutes) / total;
      final y = yOf(stage);
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTRB(x0, y - rowH * 0.32, x1, y + rowH * 0.32), const Radius.circular(3)),
        Paint()..color = kStageColors[stage].withValues(alpha: 0.85),
      );
      if (prev != null) {
        canvas.drawLine(
          Offset(x0, prev.dy),
          Offset(x0, y),
          Paint()
            ..color = Colors.white.withValues(alpha: 0.25)
            ..strokeWidth = 1,
        );
      }
      prev = Offset(x1, y);
      acc += minutes;
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_PatientHypnoPainter o) => o.t != t || o.night != night;
}

// ───────────────────────── Risk distribution ─────────────────────────

/// Horizontal stacked bar with one segment per risk level.
class RiskBar extends StatelessWidget {
  const RiskBar({super.key, required this.counts, this.height = 12});
  final Map<RiskLevel, int> counts;
  final double height;

  @override
  Widget build(BuildContext context) {
    final total = counts.values.fold<int>(0, (a, b) => a + b);
    if (total == 0) return SizedBox(height: height);
    return ClipRRect(
      borderRadius: BorderRadius.circular(height / 2),
      child: SizedBox(
        height: height,
        child: Row(
          children: [
            for (final level in RiskLevel.values)
              if ((counts[level] ?? 0) > 0)
                Expanded(
                  flex: counts[level] ?? 0,
                  child: Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(colors: [level.color, level.color.withValues(alpha: 0.7)]),
                    ),
                  ),
                ),
          ],
        ),
      ),
    );
  }
}

// ───────────────────────── Mini scatter ─────────────────────────

/// Small scatter plot with a fitted line (used for correlations).
class ScatterMini extends StatelessWidget {
  const ScatterMini({super.key, required this.xs, required this.ys, required this.color, this.size = 72});
  final List<double> xs;
  final List<double> ys;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _ScatterPainter(xs, ys, color)),
    );
  }
}

class _ScatterPainter extends CustomPainter {
  _ScatterPainter(this.xs, this.ys, this.color);
  final List<double> xs;
  final List<double> ys;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final box = RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(12));
    canvas.drawRRect(box, Paint()..color = Colors.white.withValues(alpha: 0.05));
    final n = math.min(xs.length, ys.length);
    if (n < 2) return;
    final x0 = xs.reduce(math.min), x1 = xs.reduce(math.max);
    final y0 = ys.reduce(math.min), y1 = ys.reduce(math.max);
    final sx = (x1 - x0) == 0 ? 1.0 : x1 - x0;
    final sy = (y1 - y0) == 0 ? 1.0 : y1 - y0;
    const pad = 8.0;
    Offset at(double x, double y) => Offset(
          pad + (size.width - 2 * pad) * (x - x0) / sx,
          size.height - pad - (size.height - 2 * pad) * (y - y0) / sy,
        );

    // Least-squares line y = a + b·x.
    final mx = xs.take(n).reduce((a, b) => a + b) / n;
    final my = ys.take(n).reduce((a, b) => a + b) / n;
    var sxy = 0.0;
    var sxx = 0.0;
    for (var i = 0; i < n; i++) {
      sxy += (xs[i] - mx) * (ys[i] - my);
      sxx += (xs[i] - mx) * (xs[i] - mx);
    }
    final b = sxx == 0 ? 0.0 : sxy / sxx;
    final a = my - b * mx;
    canvas.save();
    canvas.clipRRect(box);
    canvas.drawLine(
      at(x0, a + b * x0),
      at(x1, a + b * x1),
      Paint()
        ..color = color.withValues(alpha: 0.7)
        ..strokeWidth = 1.6,
    );
    canvas.restore();

    final dot = Paint()..color = color.withValues(alpha: 0.85);
    for (var i = 0; i < n; i++) {
      canvas.drawCircle(at(xs[i], ys[i]), 2.4, dot);
    }
  }

  @override
  bool shouldRepaint(_ScatterPainter o) => o.xs != xs || o.ys != ys || o.color != color;
}
