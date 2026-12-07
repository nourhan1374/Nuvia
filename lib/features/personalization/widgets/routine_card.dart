import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/glass_card.dart';
import '../state/personalization_models.dart';
import '../reminders/reminder_scheduler.dart';
import '../reminders/reminder_sync.dart';
import '../state/personalization_providers.dart';

/// Tonight's routine: bedtime reminder (with wind-down lead time), alarm,
/// smart wake window, auto-tracking and quiet hours.
class RoutineCard extends ConsumerWidget {
  const RoutineCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final schedule = ref.watch(scheduleProvider);
    final routine = ref.watch(sleepRoutineProvider);
    final reminderOn = ref.watch(bedtimeReminderOnProvider);
    final alarmOn = ref.watch(alarmOnProvider);
    final windDown = ref.watch(windDownStartProvider);
    final smartStart = ref.watch(smartWakeStartProvider);
    final routineCtrl = ref.read(sleepRoutineProvider.notifier);

    return GlassCard(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        children: [
          _ToggleRow(
            icon: Icons.bedtime_rounded,
            color: AppColors.lilac,
            title: 'Bedtime reminder',
            subtitle: reminderOn ? 'Wind down at ${tod(windDown)} · bed at ${tod(schedule.bedtime)}' : 'Off',
            value: reminderOn,
            onChanged: (v) {
              ref.read(bedtimeReminderOnProvider.notifier).state = v;
              // Turning a reminder on is the moment to ask for notification permission.
              if (v && ref.read(reminderStatusProvider).permission != ReminderPermission.granted) {
                ref.read(reminderSyncProvider).requestPermission();
              }
            },
            expanded: reminderOn,
            options: _Options(
              label: 'Remind me before bedtime',
              values: SleepRoutine.windDownOptions,
              selected: routine.windDownLeadMin,
              format: (m) => m >= 60 ? '${m ~/ 60}h' : '${m}m',
              onSelected: (m) => routineCtrl.apply((r) => r.copyWith(windDownLeadMin: m)),
            ),
          ),
          _ToggleRow(
            icon: Icons.alarm_rounded,
            color: AppColors.amber,
            title: 'Alarm',
            subtitle: alarmOn ? 'Wake up at ${tod(schedule.wake)}' : 'Off',
            value: alarmOn,
            onChanged: (v) => ref.read(alarmOnProvider.notifier).state = v,
          ),
          _ToggleRow(
            icon: Icons.wb_twilight_rounded,
            color: AppColors.sky,
            title: 'Smart wake window',
            subtitle: !alarmOn
                ? 'Turn on the alarm to use smart wake'
                : routine.smartWake
                    ? 'Between ${tod(smartStart)} and ${tod(schedule.wake)}, in light sleep'
                    : 'Off — the alarm rings at the exact time',
            value: alarmOn && routine.smartWake,
            onChanged: alarmOn ? (v) => routineCtrl.apply((r) => r.copyWith(smartWake: v)) : null,
            expanded: alarmOn && routine.smartWake,
            options: _Options(
              label: 'Window before the alarm',
              values: SleepRoutine.smartWakeOptions,
              selected: routine.smartWakeWindowMin,
              format: (m) => '$m min',
              onSelected: (m) => routineCtrl.apply((r) => r.copyWith(smartWakeWindowMin: m)),
            ),
          ),
          const _PhoneRemindersRow(),
          _ToggleRow(
            icon: Icons.sensors_rounded,
            color: AppColors.mint,
            title: 'Auto-track sleep',
            subtitle: 'Starts when the mattress senses you lie down',
            value: routine.autoTrack,
            onChanged: (v) => routineCtrl.apply((r) => r.copyWith(autoTrack: v)),
          ),
          _ToggleRow(
            icon: Icons.do_not_disturb_on_rounded,
            color: AppColors.coral,
            title: 'Quiet after bedtime',
            subtitle: 'Silence notifications (Guardian alerts still come through)',
            value: routine.quietAfterBedtime,
            onChanged: (v) => routineCtrl.apply((r) => r.copyWith(quietAfterBedtime: v)),
          ),
        ],
      ),
    );
  }
}

/// A list of minute values picked with the shared [SegmentedPill].
class _Options {
  const _Options({
    required this.label,
    required this.values,
    required this.selected,
    required this.format,
    required this.onSelected,
  });

  final String label;
  final List<int> values;
  final int selected;
  final String Function(int) format;
  final ValueChanged<int> onSelected;
}

class _ToggleRow extends StatelessWidget {
  const _ToggleRow({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
    this.expanded = false,
    this.options,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool>? onChanged;
  final bool expanded;
  final _Options? options;

  @override
  Widget build(BuildContext context) {
    final opts = options;
    final index = opts == null ? -1 : opts.values.indexOf(opts.selected);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      child: Column(
        children: [
          Row(
            children: [
              AnimatedScale(
                scale: value ? 1 : 0.85,
                duration: const Duration(milliseconds: 300),
                curve: Curves.easeOutBack,
                child: IconBubble(icon, color: color, size: 38),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: AppText.body(14, color: Colors.white, weight: FontWeight.w600)),
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 250),
                      child: Text(subtitle, key: ValueKey(subtitle), style: AppText.body(11.5)),
                    ),
                  ],
                ),
              ),
              Switch(value: value, onChanged: onChanged),
            ],
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: opts == null || !expanded
                ? const SizedBox(width: double.infinity)
                : Padding(
                    padding: const EdgeInsets.fromLTRB(50, 8, 0, 4),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(opts.label, style: AppText.body(11.5, color: AppColors.textLow)),
                        const SizedBox(height: 6),
                        SegmentedPill(
                          height: 36,
                          options: [for (final v in opts.values) opts.format(v)],
                          index: index < 0 ? 0 : index,
                          onChanged: (i) => opts.onSelected(opts.values[i]),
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

/// Whether phone reminders (wind-down, jet-lag steps, pre-shift nap) are on
/// this device, with an "Allow" button when notification permission is missing.
class _PhoneRemindersRow extends ConsumerWidget {
  const _PhoneRemindersRow();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(reminderStatusProvider);
    final next = status.next;
    final (String text, bool canAllow) = switch (status.permission) {
      ReminderPermission.unsupported => ('Phone reminders work in the Android app.', false),
      ReminderPermission.granted when next != null => (
          '${status.scheduled} scheduled · next: ${next.kind.label} ${weekdayShort[next.at.weekday - 1]} ${tod(TimeOfDay.fromDateTime(next.at))}',
          false
        ),
      ReminderPermission.granted => ('Allowed · no reminders needed for the next 7 days', false),
      ReminderPermission.denied => ('Notifications are off for NUVIA. Allow them, or turn them on in Android Settings › Apps › nuvia.', true),
      ReminderPermission.unknown => ('Allow notifications to get wind-down, jet-lag and nap reminders.', true),
    };
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      child: Row(
        children: [
          const IconBubble(Icons.notifications_active_rounded, color: AppColors.violet, size: 38),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Phone reminders', style: AppText.body(14, color: Colors.white, weight: FontWeight.w600)),
                Text(status.error ?? text, style: AppText.body(11.5, color: status.error != null ? AppColors.amber : AppColors.textMid)),
              ],
            ),
          ),
          if (canAllow)
            TextButton(
              onPressed: () async {
                final result = await ref.read(reminderSyncProvider).requestPermission();
                if (!context.mounted) return;
                showNuviaSnack(
                  context,
                  result == ReminderPermission.granted
                      ? 'Reminders are on'
                      : 'Notifications stay off — you can turn them on later in Android Settings',
                  icon: result == ReminderPermission.granted ? Icons.check_circle_rounded : Icons.info_rounded,
                );
              },
              child: Text('Allow', style: AppText.body(13, color: AppColors.lavender, weight: FontWeight.w800)),
            ),
        ],
      ),
    );
  }
}
