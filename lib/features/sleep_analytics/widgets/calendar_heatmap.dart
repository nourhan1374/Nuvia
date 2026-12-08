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
    final shown = widget.nights.take(count).toList().reversed.toList(); // oldest first
    final first = shown.first.date;
    final lead = first.weekday - 1; // Monday-first grid
    final cells = lead + shown.length;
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
                      Expanded(child: _cell(r * 7 + col - lead, shown, r + col)),
                  ],
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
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
      ],
    );
  }

  Widget _cell(int i, List<SleepNight> shown, int diag) {
    if (i < 0 || i >= shown.length) return const AspectRatio(aspectRatio: 1, child: SizedBox());
    final n = shown[i];
    final start = (diag / 12).clamp(0.0, 0.6).toDouble();
    final t = Curves.easeOutBack.transform(Interval(start, (start + 0.4).clamp(0.0, 1.0).toDouble()).transform(_c.value));
    final color = AppColors.score(n.score);
    final originalIndex = shown.length - 1 - i; // back to "0 = last night"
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
