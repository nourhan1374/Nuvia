import 'package:material_ui/material_ui.dart';

import '../../../core/models/sleep_night.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/glass_card.dart';
import '../../../core/widgets/sensor_chart.dart';

typedef _Metric = ({String label, String unit, double Function(SleepNight n) read});

double _eco2Avg(SleepNight n) => n.eco2.isEmpty ? 0 : n.eco2.reduce((a, b) => a + b) / n.eco2.length;

final Map<String, List<_Metric>> _metrics = {
  'ADXL355': [
    (label: 'Heart rate', unit: 'bpm', read: (n) => n.hrAvg),
    (label: 'Breathing', unit: '/min', read: (n) => n.respAvg),
    (label: 'Restless', unit: '', read: (n) => n.restlessMoments.toDouble()),
  ],
  'FSR': [
    (label: 'In bed', unit: 'h', read: (n) => n.timeInBedMin / 60),
    (label: 'Bed exits', unit: '', read: (n) => n.bedExits.toDouble()),
  ],
  'INMP441': [
    (label: 'Snores', unit: '', read: (n) => n.snoreEvents.toDouble()),
    (label: 'Coughs', unit: '', read: (n) => n.coughEvents.toDouble()),
    (label: 'Sound', unit: 'dB', read: (n) => n.soundAvg),
  ],
  'SHT31': [
    (label: 'Temperature', unit: '°C', read: (n) => n.tempAvg),
    (label: 'Humidity', unit: '%', read: (n) => n.humidityAvg),
  ],
  'SGP30': [
    (label: 'TVOC', unit: 'ppb', read: (n) => n.tvocAvg),
    (label: 'eCO₂', unit: 'ppm', read: _eco2Avg),
  ],
};

/// Short chip names. The shared names are long for a chip, and the air
/// sensor's ("Asthma detected") reads like a diagnosis, which the app must
/// never claim (it measures TVOC and eCO₂ only).
const _chipLabels = {
  'ADXL355': 'Heart & breathing',
  'FSR': 'Body pressure',
  'INMP441': 'Sound',
  'SHT31': 'Climate',
  'SGP30': 'Air quality',
};

class SensorTrendCard extends StatefulWidget {
  const SensorTrendCard({super.key, required this.nights});
  final List<SleepNight> nights;

  @override
  State<SensorTrendCard> createState() => _SensorTrendCardState();
}

class _SensorTrendCardState extends State<SensorTrendCard> {
  int _sensor = 0;
  int _metric = 0;

  static String _fmt(double v) {
    if (v.abs() >= 100 || v == v.roundToDouble()) return v.round().toString();
    return v.toStringAsFixed(1);
  }

  @override
  Widget build(BuildContext context) {
    final nights = widget.nights;
    final info = kSensors[_sensor];
    final metrics = _metrics[info.part]!;
    final metric = metrics[_metric.clamp(0, metrics.length - 1)];
    final values = [for (final n in nights) metric.read(n)];
    final hasData = values.isNotEmpty;
    final mn = hasData ? values.reduce((a, b) => a < b ? a : b) : 0.0;
    final mx = hasData ? values.reduce((a, b) => a > b ? a : b) : 0.0;
    final avg = hasData ? values.reduce((a, b) => a + b) / values.length : 0.0;

    Widget stat(String label, double v) => Expanded(
          child: Column(
            children: [
              Text(label, style: AppText.label),
              const SizedBox(height: 2),
              Text('${_fmt(v)} ${metric.unit}'.trim(), style: AppText.display(14, color: AppColors.textHi)),
            ],
          ),
        );

    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Sensor trends', style: AppText.display(16)),
          Text('One value per night', style: AppText.body(11, color: AppColors.textLow)),
          const SizedBox(height: 14),
          SizedBox(
            height: 40,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                for (var i = 0; i < kSensors.length; i++)
                  _SensorChip(
                    info: kSensors[i],
                    selected: i == _sensor,
                    onTap: () => setState(() {
                      _sensor = i;
                      _metric = 0;
                    }),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          if (metrics.length > 1) ...[
            SegmentedPill(
              height: 36,
              options: [for (final m in metrics) m.label],
              index: _metric,
              onChanged: (i) => setState(() => _metric = i),
            ),
            const SizedBox(height: 16),
          ],
          SensorLineChart(
            animate: true,
            unit: metric.unit,
            xLabel: (i) {
              final d = nights[i].date;
              return nights.length <= 7 ? weekdayShort[d.weekday - 1] : '${d.day}';
            },
            series: [ChartSeries(metric.label, values, info.color)],
          ),
          if (hasData) ...[
            const SizedBox(height: 14),
            Row(children: [stat('MIN', mn), stat('AVG', avg), stat('MAX', mx)]),
          ],
        ],
      ),
    );
  }
}

class _SensorChip extends StatelessWidget {
  const _SensorChip({required this.info, required this.selected, required this.onTap});
  final SensorInfo info;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: _chipLabels[info.part] ?? info.name,
      excludeSemantics: true,
      child: Pressable(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOutCubic,
          margin: const EdgeInsets.only(right: 8),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            color: selected ? info.color.withValues(alpha: 0.22) : Colors.white.withValues(alpha: 0.05),
            border: Border.all(
              color: selected ? info.color.withValues(alpha: 0.6) : Colors.white.withValues(alpha: 0.06),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(info.icon, size: 16, color: selected ? info.color : AppColors.textLow),
              const SizedBox(width: 6),
              Text(
                _chipLabels[info.part] ?? info.name,
                style: AppText.body(12, color: selected ? AppColors.textHi : AppColors.textLow, weight: FontWeight.w700),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
