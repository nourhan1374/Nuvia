import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../theme/app_theme.dart';

/// Static description of each hardware sensor — shared by every module.
class SensorInfo {
  const SensorInfo(this.id, this.part, this.name, this.role, this.bus, this.rate, this.icon, this.color);
  final String id;

  /// Hardware part number (used internally to match data to sensors).
  final String part;

  /// Name shown to the user.
  final String name;
  final String role;
  final String bus;
  final String rate;
  final IconData icon;
  final Color color;
}

const kSensors = [
  SensorInfo('adxl', 'ADXL355', 'Heart rate', 'Heart rate · breathing · movement', 'SPI', '50 Hz', Icons.vibration_rounded, AppColors.adxl),
  SensorInfo('fsr', 'FSR', 'Body pressure', 'Occupancy · pressure (mmHg) · bed exits', 'ADC', '10 Hz', Icons.touch_app_rounded, AppColors.fsr),
  SensorInfo('mic', 'INMP441', 'Snoring & coughing', 'Sound · snoring · coughing', 'I²S', '16 kHz', Icons.mic_rounded, AppColors.mic),
  SensorInfo('sht', 'SHT31', 'Humidity & room temperature', 'Temperature · humidity', 'I²C', '1 Hz', Icons.thermostat_rounded, AppColors.sht),
  SensorInfo('sgp', 'SGP30', 'Asthma detected', 'TVOC · eCO₂ air quality', 'I²C', '1 Hz', Icons.air_rounded, AppColors.sgp),
];

/// User-facing name for a hardware part number (FSR -> Body pressure).
String sensorLabel(String part) {
  for (final k in kSensors) {
    if (k.part == part) return k.name;
  }
  return part;
}

class ChartSeries {
  const ChartSeries(this.label, this.values, this.color, {this.fill = true});
  final String label;
  final List<double> values;
  final Color color;
  final bool fill;
}

/// Real-time line chart for sensor readings. With [animate] false it redraws
/// instantly on every update, which makes high-rate data scroll smoothly.
class SensorLineChart extends StatelessWidget {
  const SensorLineChart({
    super.key,
    required this.series,
    this.height = 160,
    this.minY,
    this.maxY,
    this.threshold,
    this.thresholdLabel,
    this.unit = '',
    this.animate = false,
    this.xLabel,
    this.curved = true,
    this.band,
  });

  final List<ChartSeries> series;
  final double height;
  final double? minY;
  final double? maxY;
  final double? threshold;
  final String? thresholdLabel;
  final String unit;
  final bool animate;
  final String Function(int index)? xLabel;
  final bool curved;
  final (double, double)? band;

  @override
  Widget build(BuildContext context) {
    final all = series.expand((s) => s.values);
    if (all.isEmpty) return SizedBox(height: height);
    var lo = minY ?? all.reduce(math.min);
    var hi = maxY ?? all.reduce(math.max);
    if (minY == null || maxY == null) {
      final pad = math.max((hi - lo) * 0.15, 0.5);
      if (minY == null) lo -= pad;
      if (maxY == null) hi += pad;
    }
    final n = series.first.values.length;
    final interval = _niceInterval((hi - lo) / 3);

    LineChartBarData bar(List<double> v, Color c, {bool fill = false, double width = 2.2, bool hidden = false}) => LineChartBarData(
          spots: [for (var i = 0; i < v.length; i++) FlSpot(i.toDouble(), v[i])],
          isCurved: curved,
          curveSmoothness: 0.2,
          preventCurveOverShooting: true,
          color: hidden ? Colors.transparent : c,
          barWidth: hidden ? 0 : width,
          isStrokeCapRound: true,
          dotData: const FlDotData(show: false),
          belowBarData: BarAreaData(
            show: fill && !hidden,
            gradient: LinearGradient(
              colors: [c.withValues(alpha: 0.35), c.withValues(alpha: 0)],
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
            ),
          ),
        );

    final bars = <LineChartBarData>[
      if (band != null) ...[
        bar(List.filled(n, band!.$1), Colors.transparent, hidden: true),
        bar(List.filled(n, band!.$2), Colors.transparent, hidden: true),
      ],
      for (final s in series) bar(s.values, s.color, fill: s.fill && series.length == 1),
    ];
    final firstData = band == null ? 0 : 2;

    return SizedBox(
      height: height,
      child: LineChart(
        LineChartData(
          minY: lo,
          maxY: hi,
          minX: 0,
          maxX: math.max(1, n - 1).toDouble(),
          clipData: const FlClipData.all(),
          lineBarsData: bars,
          betweenBarsData: band == null
              ? const []
              : [BetweenBarsData(fromIndex: 0, toIndex: 1, color: Colors.white.withValues(alpha: 0.08))],
          extraLinesData: threshold == null
              ? const ExtraLinesData()
              : ExtraLinesData(horizontalLines: [
                  HorizontalLine(
                    y: threshold!,
                    color: Colors.white.withValues(alpha: 0.45),
                    strokeWidth: 1,
                    dashArray: [5, 4],
                    label: HorizontalLineLabel(
                      show: thresholdLabel != null,
                      alignment: Alignment.topRight,
                      style: AppText.body(11, color: Colors.white70, weight: FontWeight.w600),
                      labelResolver: (_) => thresholdLabel ?? '',
                    ),
                  ),
                ]),
          gridData: FlGridData(
            show: true,
            drawVerticalLine: false,
            horizontalInterval: interval,
            getDrawingHorizontalLine: (_) => FlLine(color: Colors.white.withValues(alpha: 0.07), strokeWidth: 1),
          ),
          borderData: FlBorderData(show: false),
          titlesData: FlTitlesData(
            topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 40,
                interval: interval,
                getTitlesWidget: (value, meta) {
                  if (value == meta.min || value == meta.max) return const SizedBox.shrink();
                  return Text(_fmt(value), style: AppText.body(11, color: AppColors.textLow));
                },
              ),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: xLabel != null,
                reservedSize: 22,
                interval: math.max(1, (n / 4).floor()).toDouble(),
                getTitlesWidget: (value, meta) {
                  final i = value.round();
                  final step = math.max(1, (n / 4).floor());
                  // fl_chart also labels the last point; skip it when it falls
                  // between two steps, or it prints on top of its neighbour.
                  if (xLabel == null || i < 0 || i >= n || i % step != 0) return const SizedBox.shrink();
                  return Padding(
                    padding: const EdgeInsets.only(top: 5),
                    child: Text(xLabel!(i), style: AppText.body(11, color: AppColors.textLow)),
                  );
                },
              ),
            ),
          ),
          lineTouchData: LineTouchData(
            enabled: animate,
            touchTooltipData: LineTouchTooltipData(
              getTooltipColor: (_) => AppColors.bgDeep,
              getTooltipItems: (spots) => spots
                  .map((s) => s.barIndex < firstData
                      ? null
                      : LineTooltipItem(
                          '${_fmt(s.y)} $unit',
                          AppText.body(11.5, color: series[s.barIndex - firstData].color, weight: FontWeight.w700),
                        ))
                  .toList(),
            ),
          ),
        ),
        duration: animate ? const Duration(milliseconds: 600) : Duration.zero,
      ),
    );
  }

  static String _fmt(double v) => v.abs() >= 100 ? v.round().toString() : v.toStringAsFixed(v.abs() < 10 ? 1 : 0);

  static double _niceInterval(double raw) {
    if (raw <= 0) return 1;
    final mag = math.pow(10, (math.log(raw) / math.ln10).floor()).toDouble();
    final n = raw / mag;
    final nice = n < 1.5 ? 1 : (n < 3 ? 2 : (n < 7 ? 5 : 10));
    return nice.toDouble() * mag;
  }
}

/// Animated vertical bars, e.g. load per FSR zone.
class SensorBarChart extends StatelessWidget {
  const SensorBarChart({
    super.key,
    required this.values,
    required this.labels,
    required this.color,
    required this.maxY,
    this.unit = '',
    this.height = 170,
  });

  final List<double> values;
  final List<String> labels;
  final Color color;
  final double maxY;
  final String unit;
  final double height;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      child: BarChart(
        BarChartData(
          maxY: maxY,
          alignment: BarChartAlignment.spaceAround,
          gridData: FlGridData(
            show: true,
            drawVerticalLine: false,
            horizontalInterval: maxY / 4,
            getDrawingHorizontalLine: (_) => FlLine(color: Colors.white.withValues(alpha: 0.07), strokeWidth: 1),
          ),
          borderData: FlBorderData(show: false),
          titlesData: FlTitlesData(
            topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 32,
                interval: maxY / 4,
                getTitlesWidget: (v, m) => Text(v.round().toString(), style: AppText.body(11, color: AppColors.textLow)),
              ),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 34,
                getTitlesWidget: (v, m) {
                  final i = v.round();
                  if (i < 0 || i >= labels.length) return const SizedBox.shrink();
                  return Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(labels[i], textAlign: TextAlign.center, style: AppText.body(11, color: AppColors.textMid)),
                  );
                },
              ),
            ),
          ),
          barTouchData: BarTouchData(
            touchTooltipData: BarTouchTooltipData(
              getTooltipColor: (_) => AppColors.bgDeep,
              getTooltipItem: (g, gi, rod, ri) => BarTooltipItem(
                '${rod.toY.toStringAsFixed(1)} $unit',
                AppText.body(11.5, color: Colors.white, weight: FontWeight.w700),
              ),
            ),
          ),
          barGroups: [
            for (var i = 0; i < values.length; i++)
              BarChartGroupData(
                x: i,
                barRods: [
                  BarChartRodData(
                    toY: values[i].clamp(0, maxY).toDouble(),
                    width: values.length > 6 ? 12 : 22,
                    borderRadius: BorderRadius.circular(8),
                    gradient: LinearGradient(
                      colors: [color.withValues(alpha: 0.45), color],
                      begin: Alignment.bottomCenter,
                      end: Alignment.topCenter,
                    ),
                    backDrawRodData: BackgroundBarChartRodData(show: true, toY: maxY, color: Colors.white.withValues(alpha: 0.06)),
                  ),
                ],
              ),
          ],
        ),
        duration: const Duration(milliseconds: 700),
        curve: Curves.easeOutCubic,
      ),
    );
  }
}

/// Small sparkline for summary tiles.
class Sparkline extends StatelessWidget {
  const Sparkline({super.key, required this.values, required this.color, this.height = 36});
  final List<double> values;
  final Color color;
  final double height;

  @override
  Widget build(BuildContext context) {
    if (values.length < 2) return SizedBox(height: height);
    final lo = values.reduce(math.min), hi = values.reduce(math.max);
    final pad = math.max((hi - lo) * 0.2, 0.3);
    return SizedBox(
      height: height,
      child: LineChart(
        LineChartData(
          minY: lo - pad,
          maxY: hi + pad,
          lineTouchData: const LineTouchData(enabled: false),
          gridData: const FlGridData(show: false),
          borderData: FlBorderData(show: false),
          titlesData: const FlTitlesData(show: false),
          lineBarsData: [
            LineChartBarData(
              spots: [for (var i = 0; i < values.length; i++) FlSpot(i.toDouble(), values[i])],
              isCurved: true,
              preventCurveOverShooting: true,
              color: color,
              barWidth: 2,
              dotData: const FlDotData(show: false),
              belowBarData: BarAreaData(
                show: true,
                gradient: LinearGradient(
                  colors: [color.withValues(alpha: 0.35), color.withValues(alpha: 0)],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
              ),
            ),
          ],
        ),
        duration: Duration.zero,
      ),
    );
  }
}

/// Legend chip for multi-series charts.
class LegendDot extends StatelessWidget {
  const LegendDot(this.label, this.color, {super.key});
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(width: 10, height: 4, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(2))),
          const SizedBox(width: 5),
          Text(label, style: AppText.body(11, color: AppColors.textMid, weight: FontWeight.w500)),
        ],
      );
}
