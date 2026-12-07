import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/common.dart';
import '../../logic/mode_insights.dart';
import 'program_common.dart';

/// A 7-day bar chart for a mode (Athlete recovery, Travel adjustment, Elderly
/// bed exits). Days without a value show a faint stub and "—", with the
/// reason in the tooltip-free legend below, so missing data is never drawn as 0.
class WeeklyChartCard extends StatelessWidget {
  const WeeklyChartCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.days,
    required this.color,
    required this.unit,
    required this.maxY,
    required this.emptyText,
    this.isGood,
    this.badge,
    this.footnote,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final List<DayValue> days;
  final Color color;

  /// Shown after values, e.g. "" for a score or " exits".
  final String unit;
  final double maxY;

  /// Shown instead of the chart when no day has a value.
  final String emptyText;

  /// Colours a bar: true = good (mode colour), false = needs attention (amber).
  final bool Function(double value)? isGood;
  final Widget? badge;
  final String? footnote;

  @override
  Widget build(BuildContext context) {
    final withValues = days.where((d) => d.value != null).toList();
    final notes = {
      for (final d in days)
        if (d.value == null && d.note != null) d.note!
    };
    return ProgramCard(
      icon: icon,
      title: title,
      subtitle: subtitle,
      color: color,
      badge: badge,
      child: withValues.isEmpty
          ? EmptyLine(emptyText, icon: Icons.bar_chart_rounded)
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  label: '$title, last 7 days: ${[
                    for (final d in days)
                      '${weekdayShort[d.day.weekday - 1]} ${d.value == null ? 'no value' : '${d.value!.round()}$unit'}',
                  ].join(', ')}',
                  child: SizedBox(height: 150, child: _chart()),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    for (final d in days)
                      Expanded(
                        child: Text(
                          d.value == null ? '—' : '${d.value!.round()}',
                          textAlign: TextAlign.center,
                          style: AppText.body(11.5,
                              color: d.value == null ? AppColors.textLow : AppColors.textHi, weight: FontWeight.w700),
                        ),
                      ),
                  ],
                ),
                if (notes.isNotEmpty) Hint('— = ${notes.join(' · ')}'),
                if (footnote != null) Hint(footnote!),
              ],
            ),
    );
  }

  Widget _chart() {
    return BarChart(
      BarChartData(
        maxY: maxY,
        minY: 0,
        alignment: BarChartAlignment.spaceAround,
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
          horizontalInterval: maxY / 4,
          getDrawingHorizontalLine: (_) => FlLine(color: Colors.white.withValues(alpha: 0.05), strokeWidth: 1),
        ),
        borderData: FlBorderData(show: false),
        barTouchData: BarTouchData(enabled: false),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 28,
              interval: maxY / 4,
              getTitlesWidget: (v, m) =>
                  Text(v.round().toString(), style: AppText.body(10.5, color: AppColors.textLow)),
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 30,
              getTitlesWidget: (v, m) {
                final i = v.round();
                if (i < 0 || i >= days.length) return const SizedBox.shrink();
                final d = days[i].day;
                final isToday = i == days.length - 1;
                return Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    '${isToday ? 'Today' : weekdayShort[d.weekday - 1]}\n${d.day}/${d.month}',
                    textAlign: TextAlign.center,
                    style: AppText.body(9.5, color: isToday ? AppColors.textHi : AppColors.textLow, height: 1.1),
                  ),
                );
              },
            ),
          ),
        ),
        barGroups: [
          for (var i = 0; i < days.length; i++)
            BarChartGroupData(
              x: i,
              barRods: [
                BarChartRodData(
                  // Missing days get a short grey stub so the gap is visible but never read as a value.
                  toY: days[i].value ?? maxY * 0.04,
                  width: 16,
                  borderRadius: BorderRadius.circular(8),
                  color: days[i].value == null
                      ? Colors.white.withValues(alpha: 0.12)
                      : (isGood == null || isGood!(days[i].value!) ? color : AppColors.amber),
                  backDrawRodData:
                      BackgroundBarChartRodData(show: true, toY: maxY, color: Colors.white.withValues(alpha: 0.035)),
                ),
              ],
            ),
        ],
      ),
    );
  }
}
