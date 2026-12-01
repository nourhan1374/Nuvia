import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/glass_card.dart';
import '../logic/schedule_math.dart';
import '../state/personalization_providers.dart';

/// "Keeping to plan": how the last week's real bedtimes (FSR occupancy)
/// compare with the planned bedtime and goal, with one practical tip.
class ScheduleInsightCard extends ConsumerWidget {
  const ScheduleInsightCard({super.key});

  /// Bars are scaled so a 90-minute deviation fills half the chart.
  static const _maxDeviation = 90;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final insight = ref.watch(scheduleInsightProvider);
    final planned = ref.watch(scheduleProvider).bedtime;
    final windDown = ref.watch(windDownStartProvider);
    final nights = ref.watch(historyProvider).take(insight.nights).toList().reversed.toList();
    final tip = ScheduleInsights.tip(insight, windDownStart: windDown);

    if (insight.isEmpty) {
      return GlassCard(child: Text(tip, style: AppText.body(13, height: 1.5)));
    }

    final consistencyColor = insight.consistency >= 75
        ? AppColors.mint
        : insight.consistency >= 50
            ? AppColors.amber
            : AppColors.coral;

    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Last ${insight.nights} nights', style: AppText.display(15.5)),
                    Text('Planned bedtime ${tod(planned)}', style: AppText.body(11.5)),
                  ],
                ),
              ),
              ChipTag('${insight.consistency}% regular', color: consistencyColor, icon: Icons.timeline_rounded),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              _Stat(label: 'Avg bedtime', value: tod(insight.averageBedtime)),
              _Stat(label: 'On schedule', value: '${insight.onScheduleNights}/${insight.nights}'),
              _Stat(label: 'Goal met', value: '${insight.goalMetNights}/${insight.nights}'),
            ],
          ),
          const SizedBox(height: 16),
          Semantics(
            label: 'Bedtime difference from plan for each of the last ${insight.nights} nights',
            child: SizedBox(
              height: 78,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < insight.deviationsMin.length; i++)
                    Expanded(
                      child: _DeviationBar(
                        deviation: insight.deviationsMin[i],
                        maxDeviation: _maxDeviation,
                        label: i < nights.length ? weekdayShort[nights[i].bedtime.weekday - 1].substring(0, 2) : '',
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 12,
            runSpacing: 4,
            children: [
              _legend(AppColors.mint, 'within ${ScheduleInsights.toleranceMin} min'),
              _legend(AppColors.amber, 'later'),
              _legend(AppColors.sky, 'earlier'),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.lightbulb_rounded, size: 16, color: AppColors.amber),
              const SizedBox(width: 8),
              Expanded(child: Text(tip, style: AppText.body(12.5, color: AppColors.textHi, height: 1.45))),
            ],
          ),
        ],
      ),
    );
  }

  Widget _legend(Color c, String text) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(width: 8, height: 8, decoration: BoxDecoration(color: c, shape: BoxShape.circle)),
          const SizedBox(width: 5),
          Text(text, style: AppText.body(11, color: AppColors.textLow)),
        ],
      );
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(value, style: AppText.display(19)),
          Text(label, style: AppText.body(11.5)),
        ],
      ),
    );
  }
}

/// One night: a bar above the centre line when bedtime was later than planned,
/// below it when earlier.
class _DeviationBar extends StatelessWidget {
  const _DeviationBar({required this.deviation, required this.maxDeviation, required this.label});
  final int deviation;
  final int maxDeviation;
  final String label;

  @override
  Widget build(BuildContext context) {
    final onPlan = deviation.abs() <= ScheduleInsights.toleranceMin;
    final color = onPlan
        ? AppColors.mint
        : deviation > 0
            ? AppColors.amber
            : AppColors.sky;
    final fraction = (deviation.abs() / maxDeviation).clamp(0.08, 1.0);

    Widget half({required bool top}) {
      final show = top ? deviation >= 0 : deviation < 0;
      return Expanded(
        child: Align(
          alignment: top ? Alignment.bottomCenter : Alignment.topCenter,
          child: show
              ? TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: fraction.toDouble()),
                  duration: const Duration(milliseconds: 700),
                  curve: Curves.easeOutCubic,
                  builder: (context, f, _) => FractionallySizedBox(
                    heightFactor: f,
                    child: Container(
                      width: 10,
                      decoration: BoxDecoration(
                        color: color,
                        borderRadius: BorderRadius.circular(5),
                        boxShadow: [BoxShadow(color: color.withValues(alpha: 0.4), blurRadius: 6)],
                      ),
                    ),
                  ),
                )
              : const SizedBox.shrink(),
        ),
      );
    }

    return Column(
      children: [
        Expanded(
          child: Stack(
            children: [
              Center(child: Container(height: 1, color: Colors.white.withValues(alpha: 0.15))),
              Column(children: [half(top: true), half(top: false)]),
            ],
          ),
        ),
        const SizedBox(height: 4),
        Text(label, style: AppText.body(10.5, color: AppColors.textLow)),
      ],
    );
  }
}
