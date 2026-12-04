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
import '../../core/widgets/motion.dart';
import 'doctor_chat.dart';
import 'doctor_data.dart';
import 'doctor_state.dart';

/// Opens a patient's history (or explains why it is locked).
void openPatient(BuildContext context, DoctorPatient p) {
  if (!p.consented) {
    showNuviaSnack(context, '${p.name} has not shared their sleep data yet');
    return;
  }
  context.push('/doctor/patient/${p.id}');
}

/// Date + time picker for a visit. Returns null when cancelled.
Future<DateTime?> pickVisitTime(BuildContext context, DateTime? current, String patientName) async {
  final first = dayAgo(0);
  var initial = current == null ? dayAgo(-7) : DateTime(current.year, current.month, current.day);
  if (initial.isBefore(first)) initial = first;
  final date = await showDatePicker(
    context: context,
    initialDate: initial,
    firstDate: first,
    lastDate: dayAgo(-365),
    helpText: 'Visit for $patientName',
  );
  if (date == null || !context.mounted) return null;
  final time = await showTimePicker(
    context: context,
    initialTime: current == null ? const TimeOfDay(hour: 10, minute: 0) : TimeOfDay.fromDateTime(current),
  );
  if (time == null) return null;
  return DateTime(date.year, date.month, date.day, time.hour, time.minute);
}

/// Date + time picker for a follow-up visit; stores the booking.
Future<void> bookFollowUp(BuildContext context, WidgetRef ref, DoctorPatient p) async {
  final current = ref.read(visitOverridesProvider)[p.id] ?? p.nextVisit;
  final when = await pickVisitTime(context, current, p.name);
  if (when == null || !context.mounted) return;
  ref.read(visitOverridesProvider.notifier).update((m) => {...m, p.id: when});
  showNuviaSnack(context, 'Follow-up booked · ${visitLabel(when)}', icon: Icons.event_available_rounded);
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

class _AuroraBackdropState extends State<AuroraBackdrop> with SingleTickerProviderStateMixin, LoopingAnimation {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(seconds: 20));

  @override
  AnimationController get loop => _c;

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
      duration: const Duration(milliseconds: 450), // short: while it runs, every chart on screen redraws each frame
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
      duration: const Duration(milliseconds: 450), // short: while it runs, every chart on screen redraws each frame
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
      text: TextSpan(text: s, style: const TextStyle(fontSize: 11, color: AppColors.textLow)),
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
    final bw = math.min(22.0, slot * 0.56);
    final labelStep = math.max(1, (n / 7).ceil());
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
      if (i % labelStep == 0) _text(canvas, '${night.date.day}', Offset(cx, size.height - 14), center: true);
    }
  }

  @override
  bool shouldRepaint(_BarsPainter o) => o.t != t || o.nights != nights;
}


// ───────────────────────── Navigation & labels ─────────────────────────

/// Horizontally scrolling tab pills with optional icons and count badges.
class DoctorTabs extends StatelessWidget {
  const DoctorTabs({
    super.key,
    required this.labels,
    required this.index,
    required this.onChanged,
    this.icons = const [],
    this.counts = const [],
    this.padding = const EdgeInsets.symmetric(horizontal: 20),
  });

  final List<String> labels;
  final int index;
  final ValueChanged<int> onChanged;
  final List<IconData> icons;
  final List<int> counts;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 42,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: padding,
        itemCount: labels.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, i) {
          final on = i == index;
          final count = i < counts.length ? counts[i] : 0;
          return Pressable(
            onTap: () => onChanged(i),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                gradient: on ? AppColors.aurora : null,
                color: on ? null : Colors.white.withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(21),
                border: Border.all(color: Colors.white.withValues(alpha: on ? 0.0 : 0.08)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (i < icons.length) ...[
                    Icon(icons[i], size: 16, color: on ? Colors.white : AppColors.textLow),
                    const SizedBox(width: 6),
                  ],
                  Text(
                    labels[i],
                    style: AppText.body(13, weight: FontWeight.w700, color: on ? Colors.white : AppColors.textMid),
                  ),
                  if (count > 0) ...[
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                      decoration: BoxDecoration(
                        color: on ? Colors.white.withValues(alpha: 0.25) : AppColors.coral,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text('$count', style: AppText.body(11, weight: FontWeight.w800, color: Colors.white)),
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Small filter chip used for list filters.
class FilterPill extends StatelessWidget {
  const FilterPill({super.key, required this.label, required this.selected, required this.onTap, this.color});
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = color ?? AppColors.lavender;
    return Pressable(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? c.withValues(alpha: 0.22) : Colors.white.withValues(alpha: 0.05),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: selected ? c.withValues(alpha: 0.6) : Colors.white.withValues(alpha: 0.08)),
        ),
        child: Text(
          label,
          style: AppText.body(12, weight: FontWeight.w700, color: selected ? AppColors.textHi : AppColors.textMid),
        ),
      ),
    );
  }
}

/// Coloured dot + label, optionally with a value ("Deep 21%").
class DoctorLegend extends StatelessWidget {
  const DoctorLegend(this.color, this.label, {super.key, this.value});
  final Color color;
  final String label;
  final String? value;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(width: 8, height: 8, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3))),
        const SizedBox(width: 5),
        Text(label, style: AppText.body(11, color: AppColors.textLow)),
        if (value != null) ...[
          const SizedBox(width: 4),
          Text(value!, style: AppText.body(11, color: AppColors.textHi, weight: FontWeight.w700)),
        ],
      ],
    );
  }
}

/// "▲ 2.4" / "▼ 1.1" coloured by whether the change is good or bad.
class DeltaBadge extends StatelessWidget {
  const DeltaBadge(this.delta, {super.key, this.goodWhenUp = true, this.decimals = 1, this.suffix = ''});
  final double delta;
  final bool goodWhenUp;
  final int decimals;
  final String suffix;

  @override
  Widget build(BuildContext context) {
    final flat = delta.abs() < 0.05;
    final good = (delta > 0) == goodWhenUp;
    final c = flat
        ? AppColors.textLow
        : good
            ? AppColors.mint
            : AppColors.coral;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          flat
              ? Icons.remove_rounded
              : delta > 0
                  ? Icons.arrow_upward_rounded
                  : Icons.arrow_downward_rounded,
          size: 12,
          color: c,
        ),
        const SizedBox(width: 2),
        Text(
          flat ? 'flat' : '${delta.abs().toStringAsFixed(decimals)}$suffix',
          style: AppText.body(11, weight: FontWeight.w700, color: c),
        ),
      ],
    );
  }
}

class RiskChip extends StatelessWidget {
  const RiskChip(this.level, {super.key, this.score, this.compact = false});
  final RiskLevel level;
  final int? score;
  final bool compact; // "Moderate" instead of "Moderate risk", no icon

  @override
  Widget build(BuildContext context) {
    final text = compact ? level.short : level.label;
    return ChipTag(
      score == null ? text : '$text · $score',
      color: level.color,
      icon: compact ? null : level.icon,
    );
  }
}

/// Headline number with icon, label, caption and an optional week-on-week change.
class KpiTile extends StatelessWidget {
  const KpiTile({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
    this.decimals = 0,
    this.suffix = '',
    this.caption,
    this.delta,
    this.goodWhenUp = true,
    this.onTap,
  });

  final String label;
  final double value;
  final IconData icon;
  final Color color;
  final int decimals;
  final String suffix;
  final String? caption;
  final double? delta;
  final bool goodWhenUp;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      padding: const EdgeInsets.all(14),
      radius: 20,
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              IconBubble(icon, color: color, size: 32),
              const Spacer(),
              if (delta != null) DeltaBadge(delta!, goodWhenUp: goodWhenUp),
            ],
          ),
          const SizedBox(height: 10),
          AnimatedNumber(value: value, decimals: decimals, suffix: suffix, style: AppText.display(24)),
          Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.body(12, color: AppColors.textHi)),
          if (caption != null)
            Text(caption!, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.body(11, color: AppColors.textLow)),
        ],
      ),
    );
  }
}

/// Label on the left, value on the right (patient profile).
class InfoRow extends StatelessWidget {
  const InfoRow(this.label, this.value, {super.key, this.valueColor});
  final String label;
  final String value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 110, child: Text(label, style: AppText.body(12.5, color: AppColors.textLow))),
          Expanded(
            child: Text(value,
                style: AppText.body(13, color: valueColor ?? AppColors.textHi, weight: FontWeight.w600)),
          ),
        ],
      ),
    );
  }
}

/// Card header: icon, title, optional subtitle and trailing widget.
class CardTitle extends StatelessWidget {
  const CardTitle(this.title, {super.key, this.icon, this.color = AppColors.lavender, this.subtitle, this.trailing});
  final String title;
  final IconData? icon;
  final Color color;
  final String? subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          if (icon != null) ...[Icon(icon, size: 18, color: color), const SizedBox(width: 8)],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: AppText.body(14.5, color: AppColors.textHi, weight: FontWeight.w700)),
                if (subtitle != null) Text(subtitle!, style: AppText.body(11.5, color: AppColors.textLow)),
              ],
            ),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

// ───────────────────────── Patient & alert tiles ─────────────────────────

/// Patient row used in lists: identity, risk, last night and 14-night trend.
class PatientRowTile extends ConsumerWidget {
  const PatientRowTile({super.key, required this.patient});
  final DoctorPatient patient;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = patient;
    final pinned = ref.watch(pinnedPatientsProvider).contains(p.id);
    final reviewed = ref.watch(reviewedAlertsProvider);
    final openAlerts = p.alertsWith(thresholdsOf(ref, p.id)).where((a) => !reviewed.contains(a.id)).length;
    final unread = ref.watch(chatProvider)[p.id]?.unread ?? 0;
    final last = p.lastNight;

    return GlassCard(
      padding: const EdgeInsets.all(14),
      radius: 20,
      onTap: () => openPatient(context, p),
      borderColor: p.consented && p.risk == RiskLevel.high ? AppColors.coral.withValues(alpha: 0.45) : null,
      child: Row(
        children: [
          PatientAvatar(p, size: 46),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text('${p.name} · ${p.age}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.body(14.5, color: AppColors.textHi, weight: FontWeight.w700)),
                    ),
                    if (pinned) ...[
                      const SizedBox(width: 4),
                      const Icon(Icons.push_pin_rounded, size: 14, color: AppColors.amber),
                    ],
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  p.consented ? p.condition : 'Invited ${p.invitedDaysAgo} days ago · waiting for consent',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.body(12),
                ),
                const SizedBox(height: 7),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    if (p.consented) RiskChip(p.risk, compact: true) else const ChipTag('Pending', color: AppColors.amber),
                    if (openAlerts > 0)
                      ChipTag('$openAlerts', color: AppColors.coral, icon: Icons.notifications_active_rounded),
                    if (unread > 0) ChipTag('$unread', color: AppColors.sky, icon: Icons.chat_bubble_rounded),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (p.consented && last != null)
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('${last.score}', style: AppText.display(18, color: AppColors.score(last.score))),
                    const SizedBox(width: 4),
                    DeltaBadge(p.scoreDelta),
                  ],
                ),
                const SizedBox(height: 2),
                ScoreSpark(values: p.scoreSeries, color: AppColors.score(p.avgScore), height: 30, width: 70, strokeWidth: 2),
                const SizedBox(height: 2),
                Text(syncAgo(p.lastSyncHours),
                    style: AppText.body(11,
                        color: p.lastSyncHours >= 36 ? AppColors.amber : AppColors.textLow)),
              ],
            )
          else
            const Icon(Icons.lock_rounded, color: AppColors.textLow, size: 20),
          const Icon(Icons.chevron_right_rounded, color: AppColors.textLow),
        ],
      ),
    );
  }
}

/// One alert with patient, details and review action.
class DoctorAlertTile extends StatelessWidget {
  const DoctorAlertTile({super.key, required this.alert, this.onReview, this.showPatient = true});
  final DoctorAlert alert;
  final VoidCallback? onReview; // null → already reviewed
  final bool showPatient;

  @override
  Widget build(BuildContext context) {
    final a = alert;
    final c = a.level.color;
    return GlassCard(
      padding: EdgeInsets.zero,
      radius: 20,
      borderColor: c.withValues(alpha: onReview == null ? 0.12 : 0.35),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              width: 5,
              decoration: BoxDecoration(
                color: onReview == null ? c.withValues(alpha: 0.3) : c,
                borderRadius: const BorderRadius.horizontal(left: Radius.circular(20)),
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        IconBubble(a.icon, color: c, size: 34),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(a.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppText.body(14, color: AppColors.textHi, weight: FontWeight.w700)),
                              Text(
                                showPatient ? '${a.patient.name} · ${niceDate(a.date)}' : niceDate(a.date),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppText.body(11.5, color: AppColors.textLow),
                              ),
                            ],
                          ),
                        ),
                        ChipTag(a.level.label, color: c),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(a.detail, style: AppText.body(12.5)),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        if (showPatient)
                          Pressable(
                            onTap: () => openPatient(context, a.patient),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 4),
                              child: Text('Open patient',
                                  style: AppText.body(12.5, color: AppColors.lavender, weight: FontWeight.w700)),
                            ),
                          ),
                        const Spacer(),
                        if (onReview != null)
                          Pressable(
                            onTap: onReview,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                              decoration: BoxDecoration(
                                color: AppColors.mint.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: AppColors.mint.withValues(alpha: 0.4)),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.done_rounded, size: 14, color: AppColors.mint),
                                  const SizedBox(width: 4),
                                  Text('Mark reviewed',
                                      style: AppText.body(12, color: AppColors.mint, weight: FontWeight.w700)),
                                ],
                              ),
                            ),
                          )
                        else
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.done_all_rounded, size: 14, color: AppColors.textLow),
                              const SizedBox(width: 4),
                              Text('Reviewed', style: AppText.body(12, color: AppColors.textLow)),
                            ],
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
