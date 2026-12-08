import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/sensor_chart.dart';

class ToggleMetric {
  const ToggleMetric(this.label, this.values, this.color, this.unit, {this.threshold, this.thresholdLabel, this.decimals = 0});
  final String label;
  final List<double> values;
  final Color color;
  final String unit;
  final double? threshold;
  final String? thresholdLabel;
  final int decimals;

  double get avg => values.isEmpty ? 0 : values.reduce((a, b) => a + b) / values.length;
}

/// One chart per reading with a pill to switch, so each reading keeps its
/// own honest y-axis (no "humidity ÷ 2" on the temperature scale).
class MetricToggleChart extends StatefulWidget {
  const MetricToggleChart({super.key, required this.title, required this.metrics, required this.xLabel});
  final String title;
  final List<ToggleMetric> metrics;
  final String Function(int) xLabel;

  @override
  State<MetricToggleChart> createState() => _MetricToggleChartState();
}

class _MetricToggleChartState extends State<MetricToggleChart> {
  int _i = 0;

  @override
  Widget build(BuildContext context) {
    final m = widget.metrics[_i.clamp(0, widget.metrics.length - 1)];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: Text(widget.title, style: AppText.display(16))),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 250),
              child: Text(
                'avg ${m.avg.toStringAsFixed(m.decimals)} ${m.unit}',
                key: ValueKey(_i),
                style: AppText.body(12.5, color: Colors.white),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        SegmentedPill(
          height: 36,
          options: [for (final x in widget.metrics) x.label],
          index: _i,
          onChanged: (i) => setState(() => _i = i),
        ),
        const SizedBox(height: 14),
        if (m.values.isEmpty)
          Text('No data for this night', style: AppText.body(12.5, color: AppColors.textLow))
        else
          SensorLineChart(
            animate: true,
            unit: m.unit,
            threshold: m.threshold,
            thresholdLabel: m.thresholdLabel,
            xLabel: widget.xLabel,
            series: [ChartSeries(m.label, m.values, m.color)],
          ),
      ],
    );
  }
}
