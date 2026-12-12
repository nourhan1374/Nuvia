import 'package:material_ui/material_ui.dart';

import '../../../core/models/sleep_night.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/glass_card.dart';

/// Month calendar where each night glows by its score. Cells pop in with a
/// diagonal wave; tapping a night opens its daily report.
class CalendarHeatmap extends StatefulWidget {
  const CalendarHeatmap({super.key, required this.nights, required this.onSelect, this.selected});
  final List<SleepNight> nights; // index 0 = last night
  final ValueChanged<int> onSelect;

  /// The night open in the Day view (same indexing), outlined in white.
  final int? selected;

  @override
  State<CalendarHeatmap> createState() => _CalendarHeatmapState();
}

class _CalendarHeatmapState extends State<CalendarHeatmap> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1200))
    ..forward();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.nights.isEmpty) return const SizedBox.shrink();
    final count = widget.nights.length.clamp(0, 35);
    // Each night goes in the cell for its own date, so a night with no
    // recording leaves a gap instead of shifting later dates. Days are
    // counted in UTC so a daylight-saving change can't skip or repeat one.
    final first = widget.nights[count - 1].date; // oldest shown
    int dayOf(DateTime d) =>
        DateTime.utc(d.year, d.month, d.day).difference(DateTime.utc(first.year, first.month, first.day)).inDays;
    final byDay = <int, int>{
      for (var i = count - 1; i >= 0; i--) dayOf(widget.nights[i].date): i, // day → history index
    };
    final lead = first.weekday - 1; // Monday-first grid
    final cells = lead + byDay.keys.fold(0, (a, b) => b > a ? b : a) + 1;
    final rows = (cells / 7).ceil();
    return Column(
      children: [
        Row(
          children: [
            for (final d in weekdayShort)
              Expanded(child: Center(child: Text(d[0], style: AppText.label))),
          ],
        ),
        const SizedBox(height: 8),
        AnimatedBuilder(
          animation: _c,
          builder: (context, _) => Column(
            children: [
              for (var r = 0; r < rows; r++)
                Row(
                  children: [
                    for (var col = 0; col < 7; col++)
                      Expanded(child: _cell(byDay[r * 7 + col - lead], r + col)),
                  ],
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Align(
          alignment: Alignment.centerRight,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('Restless', style: AppText.body(11, color: AppColors.textLow)),
                const SizedBox(width: 6),
                for (final s in [50, 62, 75, 88])
                  Container(
                    width: 14,
                    height: 14,
                    margin: const EdgeInsets.symmetric(horizontal: 2),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(4),
                      color: AppColors.score(s).withValues(alpha: 0.75),
                    ),
                  ),
                const SizedBox(width: 6),
                Text('Great', style: AppText.body(11, color: AppColors.textLow)),
              ],
            ),
          ),
        ),
      ],
    );
  }

  /// [index] is the night's place in the history (0 = last night), or null
  /// for a day without a recorded night.
  Widget _cell(int? index, int diag) {
    if (index == null) return const AspectRatio(aspectRatio: 1, child: SizedBox());
    final n = widget.nights[index];
    final start = (diag / 12).clamp(0.0, 0.6).toDouble();
    final t = Curves.easeOutBack.transform(Interval(start, (start + 0.4).clamp(0.0, 1.0).toDouble()).transform(_c.value));
    final color = AppColors.score(n.score);
    final originalIndex = index;
    final isSelected = originalIndex == widget.selected;
    final d = n.date;
    return AspectRatio(
      aspectRatio: 1,
      child: Padding(
        padding: const EdgeInsets.all(3),
        child: Transform.scale(
          scale: t,
          child: Semantics(
            button: true,
            selected: isSelected,
            label: '${weekdayLong[d.weekday - 1]} ${d.day} ${monthShort[d.month - 1]}, score ${n.score}. Open report.',
            excludeSemantics: true,
            child: Pressable(
              onTap: () => widget.onSelect(originalIndex),
              child: Container(
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(10),
                  color: color.withValues(alpha: 0.18 + 0.6 * ((n.score - 45) / 55).clamp(0.0, 1.0)),
                  border: isSelected ? Border.all(color: Colors.white, width: 2) : null,
                  boxShadow: n.score >= 85 ? [BoxShadow(color: color.withValues(alpha: 0.45), blurRadius: 10)] : null,
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text('${d.day}', style: AppText.body(11.5, color: Colors.white, weight: FontWeight.w800)),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
