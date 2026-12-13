import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/models/sensor_packet.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';

/// Top-down mattress with one tile per FSR zone, coloured by the body
/// pressure on it (cool = light, warm = heavy). Zones follow [kFsrZones]: two per
/// row, left then right, head at the top.
class PressureMap extends StatelessWidget {
  const PressureMap({super.key, required this.values, this.max = 30, this.unit = 'mmHg'});

  /// One value per zone, in [unit] (mmHg by default, see [SensorPacket.fsrMmHg]).
  final List<double> values;

  /// The value shown as fully "heavy".
  final double max;
  final String unit;

  static Color colorFor(double t) {
    t = t.clamp(0.0, 1.0);
    const stops = [AppColors.surfaceHi, AppColors.sky, AppColors.amber, AppColors.coral];
    final x = t * (stops.length - 1);
    final i = math.min(x.floor(), stops.length - 2);
    return Color.lerp(stops[i], stops[i + 1], x - i)!;
  }

  @override
  Widget build(BuildContext context) {
    final rows = (values.length / 2).ceil();
    return Column(
      children: [
        Text('Head', style: AppText.body(11, color: AppColors.textLow)),
        const SizedBox(height: 6),
        Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: Colors.white.withValues(alpha: 0.18), width: 2),
            color: Colors.white.withValues(alpha: 0.04),
          ),
          child: Column(
            children: [
              for (var row = 0; row < rows; row++)
                Row(
                  children: [
                    for (var col = 0; col < 2; col++) Expanded(child: _tile(row * 2 + col)),
                  ],
                ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text('light', style: AppText.body(10.5, color: AppColors.textLow)),
            const SizedBox(width: 6),
            Container(
              width: 120,
              height: 6,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(3),
                gradient: LinearGradient(colors: [for (var i = 0; i <= 4; i++) colorFor(i / 4)]),
              ),
            ),
            const SizedBox(width: 6),
            Text('heavy', style: AppText.body(10.5, color: AppColors.textLow)),
          ],
        ),
      ],
    );
  }

  Widget _tile(int i) {
    if (i >= values.length) return const SizedBox.shrink();
    final v = values[i];
    final c = colorFor(v / max);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 600),
      curve: Curves.easeOutCubic,
      height: 74,
      margin: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: RadialGradient(colors: [c.withValues(alpha: 0.95), c.withValues(alpha: 0.35)], radius: 0.9),
      ),
      alignment: Alignment.center,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('${v.toStringAsFixed(1)} $unit', style: AppText.display(15, color: AppColors.bgDeep)),
          Text(i < kFsrZones.length ? kFsrZones[i] : '', style: AppText.body(10.5, color: AppColors.bgDeep)),
        ],
      ),
    );
  }
}
