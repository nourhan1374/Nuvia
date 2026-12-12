import 'package:material_ui/material_ui.dart';

import '../../../core/api/providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/glass_card.dart';
import '../logic/schedule_math.dart';

/// Bedtime + wake-up tiles, a check against the sleep goal and a one-tap
/// "fit bedtime to my goal" helper. Used by the Modes tab and mode details.
class ScheduleEditor extends StatelessWidget {
  const ScheduleEditor({
    super.key,
    required this.schedule,
    required this.goalHours,
    required this.onChanged,
    this.accent = AppColors.violet,
  });

  final SleepSchedule schedule;
  final double goalHours;
  final ValueChanged<SleepSchedule> onChanged;
  final Color accent;

  Future<void> _pick(BuildContext context, {required bool bedtime}) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: bedtime ? schedule.bedtime : schedule.wake,
      helpText: bedtime ? 'SET BEDTIME' : 'SET WAKE-UP TIME',
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: ColorScheme.dark(
            primary: accent,
            surface: AppColors.surfaceHi,
            onSurface: AppColors.textHi,
          ),
        ),
        child: child!,
      ),
    );
    if (picked == null) return;
    onChanged(bedtime ? SleepSchedule(picked, schedule.wake) : SleepSchedule(schedule.bedtime, picked));
  }

  @override
  Widget build(BuildContext context) {
    final hours = hoursInWindow(schedule.bedtime, schedule.wake);
    final short = hours + 0.01 < goalHours;
    final fitted = suggestedBedtime(schedule.wake, goalHours);
    final canFit = minutesOf(fitted) != minutesOf(schedule.bedtime);
    final goalLabel = goalHours.toStringAsFixed(goalHours % 1 == 0 ? 0 : 1);
    // The default violet is too dark for small text on the night sky.
    final linkColor = accent == AppColors.violet ? AppColors.lavender : accent;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: TimeTile(
                icon: Icons.bedtime_rounded,
                label: 'Bedtime',
                time: tod(schedule.bedtime),
                color: AppColors.lavender,
                onTap: () => _pick(context, bedtime: true),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TimeTile(
                icon: Icons.wb_sunny_rounded,
                label: 'Wake up',
                time: tod(schedule.wake),
                color: AppColors.amber,
                onTap: () => _pick(context, bedtime: false),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 300),
          child: Row(
            key: ValueKey('${minutesOf(schedule.bedtime)}_${minutesOf(schedule.wake)}_$goalHours'),
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                short ? Icons.warning_amber_rounded : Icons.check_circle_outline_rounded,
                size: 16,
                color: short ? AppColors.amber : AppColors.mint,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  short
                      ? 'This window gives ${hours.toStringAsFixed(1)}h in bed — less than your ${goalLabel}h goal.'
                      : 'This window gives ${hours.toStringAsFixed(1)}h in bed for your ${goalLabel}h goal.',
                  style: AppText.body(12.5, color: short ? AppColors.amber : AppColors.textLow, height: 1.4),
                ),
              ),
            ],
          ),
        ),
        if (canFit) ...[
          const SizedBox(height: 8),
          Pressable(
            onTap: () => onChanged(SleepSchedule(fitted, schedule.wake)),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.auto_fix_high_rounded, size: 16, color: linkColor),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      'Fit bedtime to my goal (${tod(fitted)})',
                      style: AppText.body(12.5, color: linkColor, weight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// A large, tappable time with an icon and label.
class TimeTile extends StatelessWidget {
  const TimeTile({
    super.key,
    required this.icon,
    required this.label,
    required this.time,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String time;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: '$label $time. Tap to change',
      child: GlassCard(
        onTap: onTap,
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: color, size: 18),
                const SizedBox(width: 6),
                Text(label, style: AppText.body(12.5, weight: FontWeight.w700)),
              ],
            ),
            const SizedBox(height: 8),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 300),
              transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
              child: Text(time, key: ValueKey(time), style: AppText.display(26)),
            ),
            Text('Tap to change', style: AppText.body(11, color: AppColors.textLow)),
          ],
        ),
      ),
    );
  }
}
