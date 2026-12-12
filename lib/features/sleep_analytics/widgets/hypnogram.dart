import 'package:material_ui/material_ui.dart';

import '../../../core/models/sleep_night.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../data/night_analytics.dart';

Color stageColor(SleepStage s) => switch (s) {
      SleepStage.awake => AppColors.amber,
      SleepStage.rem => AppColors.lavender,
      SleepStage.light => AppColors.sky,
      SleepStage.deep => AppColors.violet,
    };

/// Estimated sleep / wake timeline that draws itself from left to right.
/// Tap or drag across it to read the stage at that time. [events] (e.g.
/// guardian alerts) are marked along the top.
class Hypnogram extends StatefulWidget {
  const Hypnogram({super.key, required this.night, this.height = 150, this.events = const []});
  final SleepNight night;
  final double height;
  final List<DateTime> events;

  @override
  State<Hypnogram> createState() => _HypnogramState();
}

class _HypnogramState extends State<Hypnogram> {
  double? _scrub; // 0..1 across the night, null = not inspecting

  @override
  void didUpdateWidget(covariant Hypnogram old) {
    super.didUpdateWidget(old);
    if (old.night != widget.night) _scrub = null;
  }

  StageSegment? _segmentAt(double minute) {
    for (final s in widget.night.stages) {
      if (minute >= s.startMin && minute < s.endMin) return s;
    }
    return widget.night.stages.isEmpty ? null : widget.night.stages.last;
  }

  @override
  Widget build(BuildContext context) {
    final night = widget.night;
    final bed = night.bedtime;
    final mid = bed.add(Duration(minutes: night.timeInBedMin ~/ 2));
    final eventMinutes = [
      for (final e in widget.events) e.difference(bed).inSeconds / 60,
    ];
    return Column(
      children: [
        LayoutBuilder(
          builder: (context, c) {
            final w = c.maxWidth;
            void set(double dx) => setState(() => _scrub = (dx / w).clamp(0.0, 1.0));
            final scrub = _scrub;
            final minute = scrub == null ? null : scrub * night.timeInBedMin;
            final seg = minute == null ? null : _segmentAt(minute);
            return Semantics(
              label: 'Estimated sleep timeline from ${hhmm(bed)} to ${hhmm(night.wakeTime)}. '
                  'Tap or drag to read the stage at a time.',
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapDown: (d) => set(d.localPosition.dx),
                onHorizontalDragStart: (d) => set(d.localPosition.dx),
                onHorizontalDragUpdate: (d) => set(d.localPosition.dx),
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    TweenAnimationBuilder<double>(
                      key: ValueKey(night.date),
                      tween: Tween(begin: 0, end: 1),
                      duration: const Duration(milliseconds: 1400),
                      curve: Curves.easeInOutCubic,
                      builder: (context, v, _) => SizedBox(
                        height: widget.height,
                        width: double.infinity,
                        child: CustomPaint(painter: _HypnoPainter(night, v, eventMinutes, scrub)),
                      ),
                    ),
                    if (scrub != null && seg != null)
                      Positioned.fill(
                        top: -32,
                        bottom: null,
                        child: Align(
                          alignment: Alignment(-1 + 2 * scrub, -1),
                          child: _ScrubLabel(
                            time: hhmm(bed.add(Duration(minutes: minute!.round()))),
                            stage: seg.stage,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Text(hhmm(bed), style: AppText.body(11, color: AppColors.textLow)),
            const Spacer(),
            Text(hhmm(mid), style: AppText.body(11, color: AppColors.textLow)),
            const Spacer(),
            Text(hhmm(night.wakeTime), style: AppText.body(11, color: AppColors.textLow)),
          ],
        ),
        const SizedBox(height: 16),
        StageShareBar(share: stageShare([night]), minutes: {for (final s in SleepStage.values) s: night.stageMinutes(s)}),
      ],
    );
  }
}

class _ScrubLabel extends StatelessWidget {
  const _ScrubLabel({required this.time, required this.stage});
  final String time;
  final SleepStage stage;

  @override
  Widget build(BuildContext context) {
    final c = stageColor(stage);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: AppColors.bgDeep.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: c.withValues(alpha: 0.6)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(time, style: AppText.body(12, color: AppColors.textHi, weight: FontWeight.w700)),
          const SizedBox(width: 8),
          Container(width: 8, height: 8, decoration: BoxDecoration(color: c, shape: BoxShape.circle)),
          const SizedBox(width: 5),
          Text(stage.label, style: AppText.body(12, color: c, weight: FontWeight.w700)),
        ],
      ),
    );
  }
}

/// One bar split by stage share, with minutes and percent under it.
class StageShareBar extends StatelessWidget {
  const StageShareBar({super.key, required this.share, this.minutes});
  final Map<SleepStage, double> share;

  /// Minutes per stage; when null only percentages are shown (period averages).
  final Map<SleepStage, double>? minutes;

  @override
  Widget build(BuildContext context) {
    final stages = [SleepStage.deep, SleepStage.light, SleepStage.rem, SleepStage.awake];
    return Semantics(
      label: [for (final s in stages) '${s.label} ${((share[s] ?? 0) * 100).round()} percent'].join(', '),
      excludeSemantics: true,
      child: Column(
        children: [
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: const Duration(milliseconds: 900),
            curve: Curves.easeOutCubic,
            builder: (context, v, _) => ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: SizedBox(
                height: 10,
                child: Row(
                  children: [
                    for (final s in stages)
                      if ((share[s] ?? 0) > 0)
                        Expanded(
                          flex: (1000 * (share[s] ?? 0)).round().clamp(1, 1000),
                          child: FractionallySizedBox(
                            alignment: Alignment.centerLeft,
                            widthFactor: v,
                            child: Container(
                              margin: const EdgeInsets.only(right: 2),
                              color: stageColor(s),
                            ),
                          ),
                        ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              // Each legend item gets a quarter at most and shrinks to fit on
              // narrow phones or with large system text.
              for (final s in stages)
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Column(
                      children: [
                        Row(children: [
                          Container(width: 8, height: 8, decoration: BoxDecoration(color: stageColor(s), shape: BoxShape.circle)),
                          const SizedBox(width: 5),
                          Text(s.label, style: AppText.body(11.5, weight: FontWeight.w700)),
                        ]),
                        const SizedBox(height: 2),
                        Text(
                          minutes == null ? '${((share[s] ?? 0) * 100).round()}%' : '${minutes![s]!.round()}m',
                          style: AppText.display(14, color: AppColors.textHi),
                        ),
                        if (minutes != null)
                          Text('${((share[s] ?? 0) * 100).round()}%', style: AppText.body(11, color: AppColors.textLow)),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _HypnoPainter extends CustomPainter {
  _HypnoPainter(this.night, this.progress, this.events, this.scrub);
  final SleepNight night;
  final double progress;
  final List<double> events; // minutes after bedtime
  final double? scrub;

  static const _rows = [SleepStage.awake, SleepStage.rem, SleepStage.light, SleepStage.deep];

  @override
  void paint(Canvas canvas, Size size) {
    final rowH = size.height / _rows.length;
    final total = night.timeInBedMin.toDouble();
    if (total <= 0) return;

    // Guide lines
    final guide = Paint()
      ..color = Colors.white.withValues(alpha: 0.05)
      ..strokeWidth = 1;
    for (var i = 0; i < _rows.length; i++) {
      final y = rowH * (i + 0.5);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), guide);
    }

    canvas.save();
    canvas.clipRect(Rect.fromLTWH(0, 0, size.width * progress, size.height));

    Offset? prevEnd;
    final connector = Paint()
      ..color = Colors.white.withValues(alpha: 0.18)
      ..strokeWidth = 1.2;
    for (final seg in night.stages) {
      final row = _rows.indexOf(seg.stage);
      final x0 = seg.startMin / total * size.width;
      final x1 = seg.endMin / total * size.width;
      final yc = rowH * (row + 0.5);
      final r = RRect.fromRectAndRadius(
        Rect.fromLTRB(x0, yc - rowH * 0.32, x1, yc + rowH * 0.32),
        const Radius.circular(6),
      );
      final color = stageColor(seg.stage);
      final dim = scrub != null && !(scrub! * total >= seg.startMin && scrub! * total < seg.endMin);
      if (prevEnd != null) canvas.drawLine(prevEnd, Offset(x0, yc), connector);
      canvas.drawRRect(
        r,
        Paint()
          ..color = color.withValues(alpha: dim ? 0.15 : 0.5)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
      );
      canvas.drawRRect(
        r,
        Paint()
          ..shader = LinearGradient(
            colors: [color.withValues(alpha: dim ? 0.45 : 1), color.withValues(alpha: dim ? 0.3 : 0.7)],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ).createShader(r.outerRect),
      );
      prevEnd = Offset(x1, yc);
    }

    // Flagged events: a faint line through the night and a dot on top.
    for (final m in events) {
      if (m < 0 || m > total) continue;
      final x = m / total * size.width;
      canvas.drawLine(
        Offset(x, 6),
        Offset(x, size.height),
        Paint()
          ..color = AppColors.coral.withValues(alpha: 0.45)
          ..strokeWidth = 1.2,
      );
      canvas.drawCircle(Offset(x, 4), 4.5, Paint()..color = AppColors.coral);
      canvas.drawCircle(
        Offset(x, 4),
        4.5,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = Colors.white,
      );
    }
    canvas.restore();

    // Drawing head while it animates, or the inspect line.
    final head = scrub ?? (progress < 1 ? progress : null);
    if (head != null) {
      final x = size.width * head;
      canvas.drawLine(
        Offset(x, 0),
        Offset(x, size.height),
        Paint()
          ..color = Colors.white.withValues(alpha: scrub != null ? 0.85 : 0.6)
          ..strokeWidth = 1.5,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _HypnoPainter old) =>
      old.progress != progress || old.night != night || old.scrub != scrub || old.events.length != events.length;
}
