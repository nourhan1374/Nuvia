import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/api/providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/glass_card.dart';
import '../state/mode_insight_providers.dart';
import '../state/personalization_providers.dart';

/// Weekly sleep balance for every mode: sleep debt against the active goal
/// and the bedtime that came with the best nights, with a one-tap way to use
/// it. (These came from the former Standard mode.)
class SleepBalanceCard extends ConsumerWidget {
  const SleepBalanceCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final b = ref.watch(sleepBalanceProvider);
    final schedule = ref.watch(scheduleProvider);
    final goal = ref.watch(sleepGoalProvider);
    final accent = ref.watch(activeModeProvider).colors.first;

    if (b.nights == 0) {
      return GlassCard(
        child: Text('Your sleep balance appears after your first recorded night.',
            style: AppText.body(13, height: 1.45)),
      );
    }

    final debt = b.debtMin == 0 ? 'None' : '${b.debtMin ~/ 60}h ${b.debtMin % 60}m';
    final best = b.bestBedtime;
    final canUse = best != null && tod(best) != tod(schedule.bedtime);

    return GlassCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: _Figure(
                  icon: Icons.battery_charging_full_rounded,
                  label: 'Sleep debt · ${b.nights} nights',
                  value: debt,
                  color: b.debtMin >= 120 ? AppColors.amber : AppColors.mint,
                ),
              ),
              Container(width: 1, height: 38, color: Colors.white.withValues(alpha: 0.08)),
              const SizedBox(width: 14),
              Expanded(
                child: _Figure(
                  icon: Icons.star_rounded,
                  label: 'Best nights began',
                  value: best == null ? 'Not yet' : tod(best),
                  color: AppColors.lavender,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Text(
                  best == null
                      ? 'Against your ${_hours(goal)} h goal. A best bedtime needs a few more nights.'
                      : 'Against your ${_hours(goal)} h goal · average score ${b.bestScore} from then.',
                  style: AppText.body(11.5, color: AppColors.textLow, height: 1.4),
                ),
              ),
              if (canUse)
                TextButton(
                  key: const ValueKey('use-best-bedtime'),
                  onPressed: () {
                    ref.read(personalizationControllerProvider).setSchedule(SleepSchedule(best, schedule.wake));
                    showNuviaSnack(context, 'Bedtime set to ${tod(best)}');
                  },
                  child: Text('Use ${tod(best)}', style: AppText.body(12.5, color: accent, weight: FontWeight.w700)),
                ),
            ],
          ),
        ],
      ),
    );
  }

  static String _hours(double h) => h.toStringAsFixed(h % 1 == 0 ? 0 : 1);
}

class _Figure extends StatelessWidget {
  const _Figure({required this.icon, required this.label, required this.value, required this.color});
  final IconData icon;
  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 18, color: color),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(value, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.display(17)),
              Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.body(11)),
            ],
          ),
        ),
      ],
    );
  }
}
