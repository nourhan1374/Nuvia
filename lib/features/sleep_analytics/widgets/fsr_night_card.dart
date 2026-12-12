import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/models/sensor_packet.dart';
import '../../../core/models/sleep_night.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/sensor_chart.dart';
import '../data/night_fsr.dart';

class FsrNightCard extends StatelessWidget {
  const FsrNightCard({super.key, required this.night});
  final SleepNight night;

  @override
  Widget build(BuildContext context) {
    final loads = estimateZonePressures(night);
    final peak = loads.isEmpty ? 0.0 : loads.reduce(math.max);
    final avg = nightBodyPressure(night);
    final maxY = math.max(4.0, (peak * 1.1 / 4).ceil() * 4.0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: Text('Pressure per zone', style: AppText.display(16))),
            Text('Peak ${peak.toStringAsFixed(1)} mmHg', style: AppText.body(12.5, color: Colors.white)),
          ],
        ),
        Text('Average over the night', style: AppText.body(11, color: AppColors.textLow)),
        if (loads.isNotEmpty) ...[
          const SizedBox(height: 12),
          SensorBarChart(values: loads, labels: kFsrZones, color: AppColors.fsr, maxY: maxY, unit: 'mmHg'),
        ],
        if (loads.length >= 2) ...[
          const SizedBox(height: 16),
          _BalanceBar(balance: zoneBalance(loads)),
        ],
        const SizedBox(height: 18),
        Row(
          children: [
            _MiniStat(
              icon: Icons.hotel_rounded,
              color: AppColors.fsr,
              value: '${night.timeInBedMin ~/ 60}h ${night.timeInBedMin % 60}m',
              label: 'In bed',
            ),
            _MiniStat(icon: Icons.directions_walk_rounded, color: AppColors.fsr, value: '${night.bedExits}', label: 'Bed exits'),
            _MiniStat(
              icon: Icons.touch_app_rounded,
              color: AppColors.fsr,
              value: '${avg.toStringAsFixed(1)} mmHg',
              label: 'Avg pressure',
            ),
          ],
        ),
      ],
    );
  }
}

class _BalanceBar extends StatelessWidget {
  const _BalanceBar({required this.balance});
  final double balance;

  @override
  Widget build(BuildContext context) {
    final leftShare = (1 - balance) / 2;
    final leftPct = (leftShare * 100).round();
    final valueStyle = AppText.body(12, color: AppColors.textHi, weight: FontWeight.w700);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: Text('Left $leftPct%', overflow: TextOverflow.ellipsis, style: valueStyle)),
            Text('BALANCE', style: AppText.label),
            Expanded(
              child: Text('Right ${100 - leftPct}%', textAlign: TextAlign.end, overflow: TextOverflow.ellipsis, style: valueStyle),
            ),
          ],
        ),
        const SizedBox(height: 8),
        TweenAnimationBuilder<double>(
          tween: Tween(begin: 0.5, end: leftShare),
          duration: const Duration(milliseconds: 900),
          curve: Curves.easeOutCubic,
          builder: (context, v, _) => Stack(
            alignment: Alignment.center,
            children: [
              Container(
                height: 10,
                alignment: Alignment.centerLeft,
                decoration: BoxDecoration(
                  color: AppColors.fsr.withValues(alpha: 0.25),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: FractionallySizedBox(
                  widthFactor: v,
                  child: Container(
                    decoration: BoxDecoration(
                      color: AppColors.fsr,
                      borderRadius: BorderRadius.circular(6),
                    ),
                  ),
                ),
              ),
              Container(
                width: 2,
                height: 16,
                decoration: BoxDecoration(color: Colors.white54, borderRadius: BorderRadius.circular(1)),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _MiniStat extends StatelessWidget {
  const _MiniStat({required this.icon, required this.color, required this.value, required this.label});
  final IconData icon;
  final Color color;
  final String value, label;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          IconBubble(icon, color: color, size: 36),
          const SizedBox(height: 6),
          Text(value, style: AppText.display(15)),
          Text(label, style: AppText.body(11, color: AppColors.textLow)),
        ],
      ),
    );
  }
}
