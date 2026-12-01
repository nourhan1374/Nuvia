import 'package:material_ui/material_ui.dart';

import '../../../core/models/sleep_night.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';

Color stageColor(SleepStage s) => switch (s) {
      SleepStage.awake => AppColors.amber,
      SleepStage.rem => AppColors.lavender,
      SleepStage.light => AppColors.sky,
      SleepStage.deep => AppColors.violet,
    };

/// Estimated sleep / wake timeline that draws itself from left to right.
class Hypnogram extends StatelessWidget {
  const Hypnogram({super.key, required this.night, this.height = 150});
  final SleepNight night;
  final double height;

  @override
  Widget build(BuildContext context) {
    final bed = night.bedtime;
    final wake = night.wakeTime;
    final mid = bed.add(Duration(minutes: night.timeInBedMin ~/ 2));
    return Column(
      children: [
        TweenAnimationBuilder<double>(
          key: ValueKey(night.date),
          tween: Tween(begin: 0, end: 1),
          duration: const Duration(milliseconds: 1400),
          curve: Curves.easeInOutCubic,
          builder: (context, v, _) => SizedBox(
            height: height,
            width: double.infinity,
            child: CustomPaint(painter: _HypnoPainter(night, v)),
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Text(hhmm(bed), style: AppText.body(11, color: AppColors.textLow)),
            const Spacer(),
            Text(hhmm(mid), style: AppText.body(11, color: AppColors.textLow)),
            const Spacer(),
            Text(hhmm(wake), style: AppText.body(11, color: AppColors.textLow)),
          ],
        ),
        const SizedBox(height: 14),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            for (final s in SleepStage.values)
              Column(
                children: [
                  Row(children: [
                    Container(width: 8, height: 8, decoration: BoxDecoration(color: stageColor(s), shape: BoxShape.circle)),
                    const SizedBox(width: 5),
                    Text(s.label, style: AppText.body(11.5, weight: FontWeight.w700)),
                  ]),
                  const SizedBox(height: 2),
                  Text(
                    '${night.stageMinutes(s).round()}m',
                    style: AppText.display(14, color: AppColors.textHi),
                  ),
                ],
              ),
          ],
        ),
      ],
    );
  }
}

class _HypnoPainter extends CustomPainter {
  _HypnoPainter(this.night, this.progress);
  final SleepNight night;
  final double progress;

  static const _rows = [SleepStage.awake, SleepStage.rem, SleepStage.light, SleepStage.deep];

  @override
  void paint(Canvas canvas, Size size) {
    final rowH = size.height / _rows.length;
    final total = night.timeInBedMin.toDouble();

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
      if (prevEnd != null) canvas.drawLine(prevEnd, Offset(x0, yc), connector);
      canvas.drawRRect(
        r,
        Paint()
          ..color = color.withValues(alpha: 0.5)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
      );
      canvas.drawRRect(
        r,
        Paint()
          ..shader = LinearGradient(
            colors: [color, color.withValues(alpha: 0.7)],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ).createShader(r.outerRect),
      );
      prevEnd = Offset(x1, yc);
    }
    canvas.restore();

    // Drawing head
    if (progress < 1) {
      final x = size.width * progress;
      canvas.drawLine(
        Offset(x, 0),
        Offset(x, size.height),
        Paint()
          ..color = Colors.white.withValues(alpha: 0.6)
          ..strokeWidth = 1.5,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _HypnoPainter old) => old.progress != progress || old.night != night;
}
