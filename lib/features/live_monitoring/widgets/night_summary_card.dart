import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/glass_card.dart';
import '../logic/night_summary.dart';
import '../state/night_summary_provider.dart';

/// "Last night" summary card at the top of the Live screen: a short paragraph
/// in plain words, then one small tile per reading. Green dot = fine,
/// amber = worth a look. Tapping the header folds it away.
class NightSummaryCard extends ConsumerWidget {
  const NightSummaryCard({super.key});

  static (IconData, Color) look(SummaryTopic t) => switch (t) {
        SummaryTopic.sleep => (Icons.bedtime_rounded, AppColors.lavender),
        SummaryTopic.heart => (Icons.favorite_rounded, AppColors.coral),
        SummaryTopic.breathing => (Icons.air_rounded, AppColors.sky),
        SummaryTopic.snoring => (Icons.graphic_eq_rounded, AppColors.lilac),
        SummaryTopic.cough => (Icons.sick_rounded, AppColors.lilac),
        SummaryTopic.bed => (Icons.directions_walk_rounded, AppColors.amber),
        SummaryTopic.room => (Icons.thermostat_rounded, AppColors.sht),
        SummaryTopic.air => (Icons.eco_rounded, AppColors.mint),
      };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sum = ref.watch(nightSummaryProvider);
    if (sum == null) return const SizedBox.shrink();
    final collapsed = ref.watch(summaryCollapsedProvider);
    final n = sum.night;

    return GlassCard(
      glow: AppColors.lavender,
      padding: const EdgeInsets.fromLTRB(16, 12, 12, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => ref.read(summaryCollapsedProvider.notifier).state = !collapsed,
            child: Row(
              children: [
                const Icon(Icons.nights_stay_rounded, color: AppColors.lavender, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Last night · ${sum.headline}', style: AppText.display(15), overflow: TextOverflow.ellipsis),
                      Text(
                        '${hhmm(n.bedtime)} → ${hhmm(n.wakeTime)}',
                        style: AppText.body(11.5, color: AppColors.textLow),
                      ),
                    ],
                  ),
                ),
                ChipTag(
                  sum.needsLook == 0 ? 'All good' : '${sum.needsLook} to check',
                  color: sum.needsLook == 0 ? AppColors.mint : AppColors.amber,
                ),
                Icon(collapsed ? Icons.expand_more_rounded : Icons.expand_less_rounded, color: AppColors.textLow),
              ],
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: collapsed
                ? const SizedBox(width: double.infinity)
                : Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(sum.text, style: AppText.body(13, color: AppColors.textHi)),
                        const SizedBox(height: 12),
                        LayoutBuilder(builder: (context, c) {
                          // Two tiles per row on a phone, four on a wider screen.
                          final cols = c.maxWidth >= 520 ? 4 : 2;
                          const gap = 8.0;
                          final w = (c.maxWidth - gap * (cols - 1)) / cols;
                          return Wrap(
                            spacing: gap,
                            runSpacing: gap,
                            children: [for (final it in sum.items) SizedBox(width: w, child: _Tile(item: it))],
                          );
                        }),
                        const SizedBox(height: 10),
                        Text(
                          sum.outOfRange == 0
                              ? 'No readings left your normal range last night.'
                              : '${sum.outOfRange} ten-minute readings were outside your normal range last night.',
                          style: AppText.body(11, color: AppColors.textLow),
                        ),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({required this.item});
  final SummaryItem item;

  @override
  Widget build(BuildContext context) {
    final (icon, color) = NightSummaryCard.look(item.topic);
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 9, 10, 9),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: (item.ok ? Colors.white : AppColors.amber).withValues(alpha: item.ok ? 0.08 : 0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 14, color: color),
              const SizedBox(width: 5),
              Expanded(
                child: Text(item.label, style: AppText.body(11, color: AppColors.textMid), overflow: TextOverflow.ellipsis),
              ),
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(shape: BoxShape.circle, color: item.ok ? AppColors.mint : AppColors.amber),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(item.value, style: AppText.display(15), maxLines: 1, overflow: TextOverflow.ellipsis),
          Text(item.note, style: AppText.body(10.5, color: AppColors.textLow), maxLines: 2, overflow: TextOverflow.ellipsis),
        ],
      ),
    );
  }
}
