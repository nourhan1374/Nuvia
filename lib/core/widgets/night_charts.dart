import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';

import '../models/sleep_night.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import 'common.dart';

/// Line chart that grows up from the baseline on first build.
class GrowingLineChart extends StatefulWidget {
  const GrowingLineChart({
    super.key,
    required this.values,
    required this.colors,
    required this.unit,
    required this.minY,
    required this.maxY,
    this.interval = 10,
    this.xLabel,
    this.height = 170,
    this.band,
    this.highlight,
  });

  final List<double> values;
  final List<Color> colors;
  final String unit;
  final double minY;
  final double maxY;
  final double interval;
  final String Function(int index)? xLabel;
  final double height;
  final (double low, double high)? band; // personal baseline range
  final (int start, int end)? highlight; // highlighted event window

  @override
  State<GrowingLineChart> createState() => _GrowingLineChartState();
}

class _GrowingLineChartState extends State<GrowingLineChart> {
  bool _grown = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() => _grown = true);
    });
  }

  @override
  Widget build(BuildContext context) {
    final v = widget.values;
    final spots = [
      for (var i = 0; i < v.length; i++) FlSpot(i.toDouble(), _grown ? v[i] : widget.minY),
    ];
    final bars = <LineChartBarData>[
      if (widget.band != null) ...[
        LineChartBarData(
          spots: [for (var i = 0; i < v.length; i++) FlSpot(i.toDouble(), widget.band!.$1)],
          color: Colors.transparent,
          barWidth: 0,
          dotData: const FlDotData(show: false),
        ),
        LineChartBarData(
          spots: [for (var i = 0; i < v.length; i++) FlSpot(i.toDouble(), widget.band!.$2)],
          color: Colors.transparent,
          barWidth: 0,
          dotData: const FlDotData(show: false),
        ),
      ],
      LineChartBarData(
        spots: spots,
        isCurved: true,
        curveSmoothness: 0.25,
        preventCurveOverShooting: true,
        gradient: LinearGradient(colors: widget.colors),
        barWidth: 2.6,
        isStrokeCapRound: true,
        dotData: const FlDotData(show: false),
        belowBarData: BarAreaData(
          show: true,
          gradient: LinearGradient(
            colors: [widget.colors.first.withValues(alpha: 0.28), widget.colors.first.withValues(alpha: 0)],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
      ),
    ];

    return SizedBox(
      height: widget.height,
      child: LineChart(
        LineChartData(
          minY: widget.minY,
          maxY: widget.maxY,
          minX: 0,
          maxX: v.length > 1 ? (v.length - 1).toDouble() : 1,
          lineBarsData: bars,
          betweenBarsData: widget.band == null
              ? const []
              : [BetweenBarsData(fromIndex: 0, toIndex: 1, color: AppColors.teal.withValues(alpha: 0.10))],
          rangeAnnotations: widget.highlight == null
              ? const RangeAnnotations()
              : RangeAnnotations(verticalRangeAnnotations: [
                  VerticalRangeAnnotation(
                    x1: widget.highlight!.$1.toDouble(),
                    x2: widget.highlight!.$2.toDouble(),
                    color: AppColors.coral.withValues(alpha: 0.14),
                  ),
                ]),
          gridData: FlGridData(
            show: true,
            drawVerticalLine: false,
            horizontalInterval: widget.interval,
            getDrawingHorizontalLine: (_) => FlLine(color: Colors.white.withValues(alpha: 0.05), strokeWidth: 1),
          ),
          borderData: FlBorderData(show: false),
          titlesData: FlTitlesData(
            topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 34,
                interval: widget.interval,
                getTitlesWidget: (value, meta) => Text(
                  value.round().toString(),
                  style: AppText.body(11, color: AppColors.textLow),
                ),
              ),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: widget.xLabel != null,
                reservedSize: 24,
                interval: (v.length / 4).floorToDouble().clamp(1, 1000).toDouble(),
                getTitlesWidget: (value, meta) {
                  final i = value.round();
                  final step = (v.length / 4).floor().clamp(1, 1000);
                  // Skip the extra end label fl_chart adds, or it overlaps.
                  if (widget.xLabel == null || i < 0 || i >= v.length || i % step != 0) return const SizedBox.shrink();
                  return Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(widget.xLabel!(i), style: AppText.body(11, color: AppColors.textLow)),
                  );
                },
              ),
            ),
          ),
          lineTouchData: LineTouchData(
            handleBuiltInTouches: true,
            touchTooltipData: LineTouchTooltipData(
              getTooltipColor: (_) => AppColors.surfaceHi,
              getTooltipItems: (spots) => spots
                  .map((s) => s.barIndex == bars.length - 1
                      ? LineTooltipItem(
                          '${s.y.toStringAsFixed(0)} ${widget.unit}',
                          AppText.body(12, color: AppColors.textHi, weight: FontWeight.w700),
                        )
                      : null)
                  .toList(),
            ),
          ),
        ),
        duration: const Duration(milliseconds: 1100),
        curve: Curves.easeOutCubic,
      ),
    );
  }
}

/// Chart card for one vital over the night with min / avg / max chips.
class NightVitalCard extends StatelessWidget {
  const NightVitalCard({
    super.key,
    required this.night,
    required this.title,
    required this.values,
    required this.unit,
    required this.colors,
    required this.minY,
    required this.maxY,
    this.interval = 10,
  });

  final SleepNight night;
  final String title;
  final List<double> values;
  final String unit;
  final List<Color> colors;
  final double minY, maxY, interval;

  @override
  Widget build(BuildContext context) {
    if (values.isEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: AppText.display(16)),
          const SizedBox(height: 12),
          Text('No data for this night', style: AppText.body(12.5, color: AppColors.textLow)),
        ],
      );
    }
    final mn = values.reduce((a, b) => a < b ? a : b);
    final mx = values.reduce((a, b) => a > b ? a : b);
    final avg = values.reduce((a, b) => a + b) / values.length;
    Widget chip(String l, double v) => Expanded(
          child: Column(
            children: [
              Text(l, style: AppText.label),
              const SizedBox(height: 2),
              Text('${v.toStringAsFixed(v < 30 ? 1 : 0)} $unit', style: AppText.display(14, color: AppColors.textHi)),
            ],
          ),
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: AppText.display(16)),
        const SizedBox(height: 12),
        Row(children: [chip('MIN', mn), chip('AVG', avg), chip('MAX', mx)]),
        const SizedBox(height: 16),
        GrowingLineChart(
          key: ValueKey('${night.date}-$title'),
          values: values,
          colors: colors,
          unit: unit,
          minY: minY,
          maxY: maxY,
          interval: interval,
          xLabel: (i) => hhmm(night.bedtime.add(Duration(minutes: i * 10))),
        ),
      ],
    );
  }
}

/// Bar chart of scores (or hours) for a period, oldest → newest.
class PeriodBarChart extends StatefulWidget {
  const PeriodBarChart({super.key, required this.nights, required this.metric});
  final List<SleepNight> nights; // oldest first
  final int metric; // 0 score, 1 hours

  @override
  State<PeriodBarChart> createState() => _PeriodBarChartState();
}

class _PeriodBarChartState extends State<PeriodBarChart> {
  bool _grown = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() => _grown = true);
    });
  }

  @override
  Widget build(BuildContext context) {
    final n = widget.nights;
    final isScore = widget.metric == 0;
    final maxY = isScore ? 100.0 : 10.0;
    final width = n.length <= 7 ? 18.0 : 6.0;
    return SizedBox(
      height: 190,
      child: BarChart(
        BarChartData(
          maxY: maxY,
          alignment: BarChartAlignment.spaceAround,
          gridData: FlGridData(
            show: true,
            drawVerticalLine: false,
            horizontalInterval: isScore ? 25 : 2,
            getDrawingHorizontalLine: (_) => FlLine(color: Colors.white.withValues(alpha: 0.05), strokeWidth: 1),
          ),
          borderData: FlBorderData(show: false),
          titlesData: FlTitlesData(
            topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 32,
                interval: isScore ? 25 : 2,
                getTitlesWidget: (v, m) => Text(v.round().toString(), style: AppText.body(11, color: AppColors.textLow)),
              ),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 24,
                getTitlesWidget: (v, m) {
                  final i = v.round();
                  if (i < 0 || i >= n.length) return const SizedBox.shrink();
                  final d = n[i].date;
                  final show = n.length <= 7 || i % 5 == 0 || i == n.length - 1;
                  if (!show) return const SizedBox.shrink();
                  return Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      n.length <= 7 ? weekdayShort[d.weekday - 1] : '${d.day}',
                      style: AppText.body(11, color: AppColors.textLow),
                    ),
                  );
                },
              ),
            ),
          ),
          barTouchData: BarTouchData(
            touchTooltipData: BarTouchTooltipData(
              getTooltipColor: (_) => AppColors.surfaceHi,
              getTooltipItem: (group, gi, rod, ri) => BarTooltipItem(
                isScore ? '${rod.toY.round()}' : '${rod.toY.toStringAsFixed(1)} h',
                AppText.body(12, color: AppColors.textHi, weight: FontWeight.w800),
              ),
            ),
          ),
          barGroups: [
            for (var i = 0; i < n.length; i++)
              BarChartGroupData(
                x: i,
                barRods: [
                  BarChartRodData(
                    toY: _grown ? (isScore ? n[i].score.toDouble() : n[i].durationMin / 60) : 0,
                    width: width,
                    borderRadius: BorderRadius.circular(width / 2),
                    gradient: LinearGradient(
                      colors: isScore
                          ? [AppColors.violet, AppColors.score(n[i].score)]
                          : [AppColors.indigo, AppColors.lavender],
                      begin: Alignment.bottomCenter,
                      end: Alignment.topCenter,
                    ),
                    backDrawRodData: BackgroundBarChartRodData(
                      show: true,
                      toY: maxY,
                      color: Colors.white.withValues(alpha: 0.035),
                    ),
                  ),
                ],
              ),
          ],
        ),
        duration: const Duration(milliseconds: 1000),
        curve: Curves.easeOutCubic,
      ),
    );
  }
}
