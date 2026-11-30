import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/providers.dart';
import '../../core/models/sleep_mode.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/glass_card.dart';
import '../../core/widgets/score_ring.dart';
import 'doctor_data.dart';

/// Opens a patient's history (or explains why it is locked).
void openPatient(BuildContext context, DoctorPatient p) {
  if (!p.consented) {
    showNuviaSnack(context, '${p.name} has not shared their sleep data yet');
    return;
  }
  context.push('/doctor/patient/${p.id}');
}

SleepMode _modeOf(WidgetRef ref, String id) {
  final modes = ref.watch(modesProvider);
  return modes.firstWhere((m) => m.id == id, orElse: () => modes.first);
}

// ───────────────────────── Calm animated backdrop ─────────────────────────

/// Slow, soft drifting colour glow. Low contrast and a 20 s loop, so it adds
/// life without tiring the eyes.
class AuroraBackdrop extends StatefulWidget {
  const AuroraBackdrop({super.key, required this.colors, required this.height, required this.child});
  final List<Color> colors;
  final double height;
  final Widget child;

  @override
  State<AuroraBackdrop> createState() => _AuroraBackdropState();
}

class _AuroraBackdropState extends State<AuroraBackdrop> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(seconds: 20))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Widget _orb(Alignment a, double size, Color c) => Align(
        alignment: a,
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(colors: [c.withValues(alpha: 0.28), c.withValues(alpha: 0)]),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final c0 = widget.colors.first;
    final c1 = widget.colors.last;
    return SizedBox(
      height: widget.height,
      child: AnimatedBuilder(
        animation: _c,
        child: widget.child,
        builder: (context, child) {
          final t = _c.value * 2 * math.pi;
          return DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [c0.withValues(alpha: 0.36), c1.withValues(alpha: 0.12), AppColors.bg.withValues(alpha: 0)],
              ),
            ),
            child: Stack(
              fit: StackFit.expand,
              children: [
                _orb(Alignment(-0.8 + 0.25 * math.sin(t), -0.7 + 0.2 * math.cos(t)), 230, c0),
                _orb(Alignment(0.9 + 0.2 * math.cos(t * 0.8), -0.2 + 0.25 * math.sin(t * 0.8)), 210, c1),
                _orb(Alignment(0.1 + 0.3 * math.sin(t * 0.6), 0.9), 250, AppColors.lavender),
                child!,
              ],
            ),
          );
        },
      ),
    );
  }
}

// ───────────────────────── Small building blocks ─────────────────────────

class PatientAvatar extends ConsumerWidget {
  const PatientAvatar(this.patient, {super.key, this.size = 48});
  final DoctorPatient patient;
  final double size;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final m = _modeOf(ref, patient.modeId);
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          colors: patient.consented ? m.colors : [AppColors.surfaceHi, AppColors.surface],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        boxShadow: [BoxShadow(color: m.colors.first.withValues(alpha: 0.28), blurRadius: 16, spreadRadius: -4)],
      ),
      child: patient.consented
          ? Text(patient.initials, style: AppText.display(size * 0.34))
          : Icon(Icons.lock_rounded, color: Colors.white70, size: size * 0.4),
    );
  }
}

/// "Elderly mode", "Student mode", … with the mode's own icon and colour.
class ModeBadge extends ConsumerWidget {
  const ModeBadge(this.modeId, {super.key});
  final String modeId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final m = _modeOf(ref, modeId);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: m.colors.first.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: m.colors.first.withValues(alpha: 0.4)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(m.icon, size: 13, color: Colors.white),
          const SizedBox(width: 5),
          Text('${m.name} mode', style: AppText.body(11.5, color: AppColors.textHi, weight: FontWeight.w600)),
        ],
      ),
    );
  }
}

// ───────────────────────── Charts (custom painted) ─────────────────────────

/// Smooth line that draws itself from left to right.
class ScoreSpark extends StatelessWidget {
  const ScoreSpark({
    super.key,
    required this.values,
    this.color = AppColors.teal,
    this.height = 44,
    this.width,
    this.strokeWidth = 2.4,
  });
  final List<double> values;
  final Color color;
  final double height;
  final double? width;
  final double strokeWidth;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 1400),
      curve: Curves.easeOutCubic,
      builder: (context, t, _) => SizedBox(
        height: height,
        width: width,
        child: CustomPaint(painter: _SparkPainter(values, color, strokeWidth, t)),
      ),
    );
  }
}

class _SparkPainter extends CustomPainter {
  _SparkPainter(this.values, this.color, this.stroke, this.t);
  final List<double> values;
  final Color color;
  final double stroke;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.length < 2) return;
    final lo = values.reduce(math.min) - 4;
    final hi = values.reduce(math.max) + 4;
    final span = (hi - lo) < 1 ? 1.0 : (hi - lo);
    const pad = 4.0;
    final pts = <Offset>[
      for (var i = 0; i < values.length; i++)
        Offset(
          pad + (size.width - 2 * pad) * i / (values.length - 1),
          pad + (size.height - 2 * pad) * (1 - (values[i] - lo) / span),
        ),
    ];

    final line = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (var i = 1; i < pts.length; i++) {
      final mid = Offset((pts[i - 1].dx + pts[i].dx) / 2, (pts[i - 1].dy + pts[i].dy) / 2);
      line.quadraticBezierTo(pts[i - 1].dx, pts[i - 1].dy, mid.dx, mid.dy);
    }
    line.lineTo(pts.last.dx, pts.last.dy);
    final fill = Path.from(line)
      ..lineTo(pts.last.dx, size.height)
      ..lineTo(pts.first.dx, size.height)
      ..close();

    canvas.save();
    canvas.clipRect(Rect.fromLTWH(0, 0, size.width * t, size.height));
    canvas.drawPath(
      fill,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [color.withValues(alpha: 0.28), color.withValues(alpha: 0)],
        ).createShader(Rect.fromLTWH(0, 0, size.width, size.height)),
    );
    canvas.drawPath(
      line,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round,
    );
    canvas.restore();

    if (t > 0.95) {
      canvas.drawCircle(pts.last, 7, Paint()..color = color.withValues(alpha: 0.25));
      canvas.drawCircle(pts.last, 3.4, Paint()..color = Colors.white);
    }
  }

  @override
  bool shouldRepaint(_SparkPainter o) => o.t != t || o.values != values || o.color != color;
}

/// Sleep hours per night with a dashed goal line; bars rise one after another.
class SleepHoursBars extends StatelessWidget {
  const SleepHoursBars({super.key, required this.nights, this.goal = 8, this.height = 170});
  final List<PatientNight> nights; // newest first
  final double goal;
  final double height;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 1500),
      curve: Curves.easeOutCubic,
      builder: (context, t, _) => SizedBox(
        height: height,
        width: double.infinity,
        child: CustomPaint(painter: _BarsPainter(nights.reversed.toList(), goal, t)),
      ),
    );
  }
}

class _BarsPainter extends CustomPainter {
  _BarsPainter(this.nights, this.goal, this.t);
  final List<PatientNight> nights; // oldest first
  final double goal;
  final double t;

  void _text(Canvas canvas, String s, Offset o, {bool center = false}) {
    final tp = TextPainter(
      text: TextSpan(text: s, style: const TextStyle(fontSize: 9.5, color: AppColors.textLow)),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, center ? Offset(o.dx - tp.width / 2, o.dy) : o);
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (nights.isEmpty) return;
    const left = 26.0, bottom = 20.0, top = 8.0, maxH = 10.0;
    final w = size.width - left;
    final h = size.height - bottom - top;
    double yOf(double v) => top + h * (1 - v / maxH);

    final grid = Paint()
      ..color = Colors.white.withValues(alpha: 0.06)
      ..strokeWidth = 1;
    for (final v in [4.0, 6.0, 8.0, 10.0]) {
      canvas.drawLine(Offset(left, yOf(v)), Offset(size.width, yOf(v)), grid);
      _text(canvas, '${v.toInt()}h', Offset(0, yOf(v) - 6));
    }

    // Dashed goal line.
    final goalPaint = Paint()
      ..color = AppColors.mint.withValues(alpha: 0.55)
      ..strokeWidth = 1.4;
    for (var x = left; x < size.width; x += 8) {
      canvas.drawLine(Offset(x, yOf(goal)), Offset(math.min(x + 4, size.width), yOf(goal)), goalPaint);
    }

    final n = nights.length;
    final slot = w / n;
    final bw = slot * 0.56;
    for (var i = 0; i < n; i++) {
      final local = Curves.easeOutCubic.transform((t * 1.5 - i * 0.04).clamp(0.0, 1.0));
      final night = nights[i];
      final cx = left + slot * (i + 0.5);
      final c = night.hours >= goal - 0.5
          ? AppColors.teal
          : night.hours >= goal - 1.5
              ? AppColors.sky
              : AppColors.amber;
      final topY = yOf(night.hours * local);
      final rect = RRect.fromRectAndCorners(
        Rect.fromLTRB(cx - bw / 2, topY, cx + bw / 2, top + h),
        topLeft: const Radius.circular(6),
        topRight: const Radius.circular(6),
      );
      canvas.drawRRect(
        rect,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [c.withValues(alpha: 0.95), c.withValues(alpha: 0.4)],
          ).createShader(rect.outerRect),
      );
      _text(canvas, '${night.date.day}', Offset(cx, size.height - 14), center: true);
    }
  }

  @override
  bool shouldRepaint(_BarsPainter o) => o.t != t || o.nights != nights;
}

// ───────────────────────── Patient tiles ─────────────────────────

/// Rich card used on the dashboard: name, age, mode, score and 14-night trend.
class PatientCard extends StatelessWidget {
  const PatientCard({super.key, required this.patient});
  final DoctorPatient patient;

  @override
  Widget build(BuildContext context) {
    final p = patient;
    final last = p.lastNight;
    return GlassCard(
      onTap: () => openPatient(context, p),
      glow: p.consented ? AppColors.score(p.avgScore) : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              PatientAvatar(p, size: 50),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${p.name} · ${p.age}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.body(15, color: AppColors.textHi, weight: FontWeight.w700)),
                    Text(p.condition, style: AppText.body(12.5)),
                  ],
                ),
              ),
              if (p.consented)
                ScoreRing(
                  value: p.avgScore / 100,
                  size: 56,
                  stroke: 6,
                  colors: [AppColors.score(p.avgScore), AppColors.sky],
                  centerBuilder: (_) => Text(p.avgScore.round().toString(), style: AppText.display(16)),
                )
              else
                const ChipTag('Pending', color: AppColors.amber),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              ModeBadge(p.modeId),
              if (p.recentAlerts > 0) ChipTag('${p.recentAlerts} alerts this week', color: AppColors.amber, icon: Icons.flag_rounded),
              if (p.consented && p.recentAlerts == 0) const ChipTag('Stable', color: AppColors.mint, icon: Icons.check_rounded),
            ],
          ),
          if (p.consented) ...[
            const SizedBox(height: 12),
            ScoreSpark(values: p.scoreSeries, color: AppColors.score(p.avgScore), height: 52),
            const SizedBox(height: 6),
            Row(
              children: [
                Text('${p.avgHours.toStringAsFixed(1)} h avg', style: AppText.body(12, color: AppColors.textHi, weight: FontWeight.w600)),
                Text('  ·  last night ${last!.hours} h', style: AppText.body(12)),
                const Spacer(),
                Text('View history', style: AppText.body(12, color: AppColors.lavender, weight: FontWeight.w700)),
                const Icon(Icons.chevron_right_rounded, color: AppColors.lavender, size: 18),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// Compact row used on the Doctor mode page.
class PatientRowTile extends StatelessWidget {
  const PatientRowTile({super.key, required this.patient});
  final DoctorPatient patient;

  @override
  Widget build(BuildContext context) {
    final p = patient;
    return GlassCard(
      padding: const EdgeInsets.all(14),
      radius: 20,
      onTap: () => openPatient(context, p),
      child: Row(
        children: [
          PatientAvatar(p, size: 44),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${p.name} · ${p.age}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.body(14.5, color: AppColors.textHi, weight: FontWeight.w700)),
                const SizedBox(height: 2),
                Text(p.consented ? p.condition : 'Waiting for consent', style: AppText.body(12)),
                const SizedBox(height: 6),
                ModeBadge(p.modeId),
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (p.consented)
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                ScoreSpark(values: p.scoreSeries, color: AppColors.score(p.avgScore), height: 34, width: 72, strokeWidth: 2),
                const SizedBox(height: 4),
                Text('${p.avgHours.toStringAsFixed(1)} h avg', style: AppText.body(11.5, color: AppColors.textHi, weight: FontWeight.w600)),
              ],
            )
          else
            const ChipTag('Pending', color: AppColors.amber),
          const Icon(Icons.chevron_right_rounded, color: AppColors.textLow),
        ],
      ),
    );
  }
}
