import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/models/sleep_night.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';

/// Score or hours per night, oldest → newest. Tap a bar to open that night.
/// Hours show the sleep goal as a dashed line (bars that reach it turn mint);
/// scores show the period average.
class PeriodChart extends StatefulWidget {
  const PeriodChart({super.key, required this.nights, required this.metric, required this.goalHours, this.onPick});
  final List<SleepNight> nights; // oldest first
  final int metric; // 0 score, 1 hours
  final double goalHours;

  /// Index into [nights] of the tapped bar.
  final ValueChanged<int>? onPick;

  @override
  State<PeriodChart> createState() => _PeriodChartState();
}

class _PeriodChartState extends State<PeriodChart> {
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
    double value(SleepNight x) => isScore ? x.score.toDouble() : x.durationMin / 60;
    final values = [for (final x in n) value(x)];
    final avg = values.isEmpty ? 0.0 : values.reduce((a, b) => a + b) / values.length;
    final peak = values.isEmpty ? 0.0 : values.reduce(math.max);
    final maxY = isScore ? 100.0 : (math.max(math.max(peak, widget.goalHours) + 1, 10) / 2).ceil() * 2.0;
    final interval = isScore ? 25.0 : 2.0;
    final width = n.length <= 7 ? 18.0 : 6.0;
    final line = isScore ? avg : widget.goalHours;
    final goalLabel = widget.goalHours == widget.goalHours.roundToDouble()
        ? '${widget.goalHours.round()}h'
        : '${widget.goalHours}h';

    return Semantics(
      label: isScore
          ? 'Sleep score per night, average ${avg.round()}'
          : 'Hours slept per night, average ${avg.toStringAsFixed(1)}, goal $goalLabel',
      child: SizedBox(
        height: 190,
        child: BarChart(
          BarChartData(
            maxY: maxY,
            alignment: BarChartAlignment.spaceAround,
            gridData: FlGridData(
              show: true,
              drawVerticalLine: false,
              horizontalInterval: interval,
              getDrawingHorizontalLine: (_) => FlLine(color: Colors.white.withValues(alpha: 0.05), strokeWidth: 1),
            ),
            extraLinesData: ExtraLinesData(horizontalLines: [
              HorizontalLine(
                y: line,
                color: (isScore ? Colors.white : AppColors.mint).withValues(alpha: 0.6),
                strokeWidth: 1.2,
                dashArray: [5, 4],
                label: HorizontalLineLabel(
                  show: true,
                  alignment: Alignment.topRight,
                  padding: const EdgeInsets.only(right: 2, bottom: 2),
                  style: AppText.body(11, color: isScore ? Colors.white70 : AppColors.mint, weight: FontWeight.w700),
                  labelResolver: (_) => isScore ? 'avg ${avg.round()}' : 'goal $goalLabel',
                ),
              ),
            ]),
            borderData: FlBorderData(show: false),
            titlesData: FlTitlesData(
              topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              leftTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 32,
                  interval: interval,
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
              touchCallback: (event, response) {
                final spot = response?.spot;
                if (event is FlTapUpEvent && spot != null) widget.onPick?.call(spot.touchedBarGroupIndex);
              },
              touchTooltipData: BarTouchTooltipData(
                getTooltipColor: (_) => AppColors.surfaceHi,
                getTooltipItem: (group, gi, rod, ri) {
                  final d = n[group.x].date;
                  return BarTooltipItem(
                    '${weekdayShort[d.weekday - 1]} ${d.day}\n',
                    AppText.body(11, color: AppColors.textLow, weight: FontWeight.w600),
                    children: [
                      TextSpan(
                        text: isScore ? '${rod.toY.round()}' : '${rod.toY.toStringAsFixed(1)} h',
                        style: AppText.body(12.5, color: AppColors.textHi, weight: FontWeight.w800),
                      ),
                    ],
                  );
                },
              ),
            ),
            barGroups: [
              for (var i = 0; i < n.length; i++)
                BarChartGroupData(
                  x: i,
                  barRods: [
                    BarChartRodData(
                      toY: _grown ? values[i].clamp(0, maxY).toDouble() : 0,
                      width: width,
                      borderRadius: BorderRadius.circular(width / 2),
                      gradient: LinearGradient(
                        colors: isScore
                            ? [AppColors.violet, AppColors.score(n[i].score)]
                            : [AppColors.indigo, values[i] >= widget.goalHours - 0.25 ? AppColors.mint : AppColors.lavender],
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
      ),
    );
  }
}
