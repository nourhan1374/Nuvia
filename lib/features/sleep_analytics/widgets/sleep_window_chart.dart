import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/models/sleep_night.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../data/night_analytics.dart';

/// Each night as a bar from bedtime (top) to wake time (bottom), coloured by
/// score, with the planned schedule as dashed lines. Shows consistency at a
/// glance. Tap a bar to open that night.
class SleepWindowChart extends StatelessWidget {
  const SleepWindowChart({super.key, required this.nights, this.plannedBed, this.plannedWake, this.onPick, this.height = 210});
  final List<SleepNight> nights; // oldest first
  final int? plannedBed, plannedWake; // evening axis
  final ValueChanged<int>? onPick;
  final double height;

  static const _left = 42.0;
  static const _bottom = 22.0;

  @override
  Widget build(BuildContext context) {
    if (nights.isEmpty) return SizedBox(height: height);
    return LayoutBuilder(
      builder: (context, c) {
        final w = c.maxWidth;
        final slot = (w - _left) / nights.length;
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: onPick == null
              ? null
              : (d) {
                  final i = ((d.localPosition.dx - _left) / slot).floor();
                  if (i >= 0 && i < nights.length) onPick!(i);
                },
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: const Duration(milliseconds: 1000),
            curve: Curves.easeOutCubic,
            builder: (context, v, _) => SizedBox(
              height: height,
              width: w,
              child: CustomPaint(painter: _WindowPainter(nights, plannedBed, plannedWake, v)),
            ),
          ),
        );
      },
    );
  }
}

class _WindowPainter extends CustomPainter {
  _WindowPainter(this.nights, this.plannedBed, this.plannedWake, this.progress);
  final List<SleepNight> nights;
  final int? plannedBed, plannedWake;
  final double progress;

  static const _left = SleepWindowChart._left;
  static const _bottom = SleepWindowChart._bottom;

  void _text(Canvas canvas, String s, Offset at, {Color color = AppColors.textLow, bool center = false, bool right = false}) {
    final tp = TextPainter(
      text: TextSpan(text: s, style: AppText.body(11, color: color, weight: FontWeight.w600)),
      textDirection: TextDirection.ltr,
    )..layout();
    final dx = center ? at.dx - tp.width / 2 : (right ? at.dx - tp.width : at.dx);
    tp.paint(canvas, Offset(dx, at.dy - tp.height / 2));
  }

  @override
  void paint(Canvas canvas, Size size) {
    // Bed and wake on the evening axis. Wake is bed + time in bed, so a
    // daytime sleep that crosses noon still draws as one bar.
    final spans = [
      for (final n in nights)
        (eveningMinutes(n.bedtime).toDouble(), eveningMinutes(n.bedtime) + n.timeInBedMin.toDouble()),
    ];
    var lo = spans.map((s) => s.$1).reduce(math.min);
    var hi = spans.map((s) => s.$2).reduce(math.max);
    if (plannedBed != null) lo = math.min(lo, plannedBed!.toDouble());
    if (plannedWake != null) {
      var pw = plannedWake!.toDouble();
      if (plannedBed != null && pw < plannedBed!) pw += 1440;
      hi = math.max(hi, pw);
    }
    lo = ((lo - 30) / 60).floor() * 60.0;
    hi = ((hi + 30) / 60).ceil() * 60.0;
    final chartH = size.height - _bottom;
    double y(double m) => (m - lo) / (hi - lo) * chartH;

    // Hour grid, labelled every 2 hours (every hour when the window is short).
    final step = hi - lo > 8 * 60 ? 120.0 : 60.0;
    final grid = Paint()
      ..color = Colors.white.withValues(alpha: 0.06)
      ..strokeWidth = 1;
    for (var m = lo; m <= hi; m += step) {
      canvas.drawLine(Offset(_left, y(m)), Offset(size.width, y(m)), grid);
      _text(canvas, clockFromEvening(m), Offset(_left - 6, y(m)), right: true);
    }

    // Planned schedule.
    void dashed(double m, String label) {
      final yy = y(m);
      final p = Paint()
        ..color = AppColors.teal.withValues(alpha: 0.7)
        ..strokeWidth = 1.2;
      for (var x = _left; x < size.width; x += 9) {
        canvas.drawLine(Offset(x, yy), Offset(math.min(x + 5, size.width), yy), p);
      }
      _text(canvas, label, Offset(size.width, yy - 8), color: AppColors.teal, right: true);
    }

    if (plannedBed != null) dashed(plannedBed!.toDouble(), 'plan ${clockFromEvening(plannedBed!)}');
    if (plannedWake != null) {
      var pw = plannedWake!.toDouble();
      if (plannedBed != null && pw < plannedBed!) pw += 1440;
      dashed(pw, 'plan ${clockFromEvening(plannedWake!)}');
    }

    // One bar per night.
    final slot = (size.width - _left) / nights.length;
    final barW = math.min(16.0, slot * 0.55);
    for (var i = 0; i < nights.length; i++) {
      final (b, e) = spans[i];
      final cx = _left + slot * (i + 0.5);
      final top = y(b);
      final bottom = top + (y(e) - top) * progress;
      final color = AppColors.score(nights[i].score);
      final r = RRect.fromRectAndRadius(Rect.fromLTRB(cx - barW / 2, top, cx + barW / 2, bottom), Radius.circular(barW / 2));
      canvas.drawRRect(
        r,
        Paint()
          ..shader = LinearGradient(
            colors: [AppColors.lavender.withValues(alpha: 0.85), color],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ).createShader(r.outerRect),
      );

      final d = nights[i].date;
      final show = nights.length <= 7 || i % 5 == 0 || i == nights.length - 1;
      if (show) {
        _text(
          canvas,
          nights.length <= 7 ? weekdayShort[d.weekday - 1] : '${d.day}',
          Offset(cx, size.height - _bottom / 2 + 2),
          center: true,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _WindowPainter old) =>
      old.progress != progress || old.nights != nights || old.plannedBed != plannedBed || old.plannedWake != plannedWake;
}
