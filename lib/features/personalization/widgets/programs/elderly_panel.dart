import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/models/sleep_mode.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/common.dart';
import '../../state/mode_insight_providers.dart';
import '../../state/mode_programs.dart';
import '../../state/personalization_models.dart';
import '../../state/personalization_providers.dart';
import 'program_common.dart';
import 'weekly_chart.dart';

/// Elderly mode (MR23–MR26, CR02): bed exits with durations, caregiver
/// notification when the user doesn't return in time, unusual night-time
/// activity and the hours notifications may be sent.
class ElderlyPanel extends ConsumerWidget {
  const ElderlyPanel({super.key, required this.mode});
  final SleepMode mode;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plan = ref.watch(modeProgramsProvider).elderly;
    final insight = ref.watch(elderlyInsightProvider);
    final notices = ref.watch(elderlyNoticesProvider);
    final caregivers = ref.watch(careContactsProvider)['elderly'] ?? const <CareContact>[];
    final sensitivity = ref.watch(modeSensitivityProvider('elderly'));
    final ctrl = ref.read(modeProgramsProvider.notifier);
    final accent = mode.colors.first;

    return Column(
      children: [
        // MR23
        ProgramCard(
          icon: Icons.directions_walk_rounded,
          title: 'Bed exits last night',
          subtitle: 'From the mattress pressure sensors',
          color: AppColors.amber,
          badge: const DemoBadge(),
          child: insight.lastNight.isEmpty
              ? const EmptyLine('No bed exits recorded.', icon: Icons.check_circle_outline_rounded)
              : Column(
                  children: [
                    for (final e in insight.lastNight)
                      InfoLine(
                        'Left ${hhmm(e.leftAt)} · back ${hhmm(e.backAt)}',
                        '${e.minutes} min',
                        color: e.minutes > plan.noReturnMin ? AppColors.coral : null,
                      ),
                  ],
                ),
        ),

        // Weekly chart: bed exits per night against what is usual.
        Builder(builder: (context) {
          final days = ref.watch(weeklyBedExitsProvider);
          final baseline = ref.watch(personalBaselineProvider);
          final usual = baseline.bedExits.median;
          final most = days.fold<double>(0, (m, d) => d.value != null && d.value! > m ? d.value! : m);
          return WeeklyChartCard(
            title: 'Bed exits this week',
            subtitle: baseline.ready ? 'Usually about ${usual.round()} a night' : 'Per night',
            icon: Icons.bar_chart_rounded,
            days: days,
            color: accent,
            unit: ' exits',
            maxY: (most < 3 ? 4 : most + 1).ceilToDouble(),
            isGood: (v) => !baseline.ready || v <= usual + 1,
            badge: const DemoBadge(),
            emptyText: 'No nights recorded this week.',
            footnote: baseline.ready ? 'Amber: more than one above your usual number.' : null,
          );
        }),

        // MR24 + MR26
        ProgramCard(
          icon: Icons.notifications_active_rounded,
          title: 'Caregiver notifications',
          subtitle: caregivers.isEmpty
              ? 'No caregiver linked yet'
              : '${caregivers.where((c) => c.consented).length} of ${caregivers.length} caregivers accepted',
          color: accent,
          action: 'People',
          onAction: () => context.push('/modes/${mode.id}'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Notify if not back in bed within', style: AppText.label),
              const SizedBox(height: 8),
              ChoiceChips<int>(
                values: ElderlyPlan.noReturnOptions,
                selected: plan.noReturnMin,
                label: (m) => '$m min',
                color: accent,
                onSelected: (m) => ctrl.updateElderly((e) => e.copyWith(noReturnMin: m)),
              ),
              const SizedBox(height: 14),
              Text('Only between', style: AppText.label),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: OutlineButtonX(
                      label: tod(plan.notifyFrom),
                      icon: Icons.nightlight_round,
                      color: accent,
                      onPressed: () async {
                        final t =
                            await pickTime(context, initial: plan.notifyFrom, help: 'NOTIFY FROM', accent: accent);
                        if (t != null) ctrl.updateElderly((e) => e.copyWith(notifyFrom: t));
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlineButtonX(
                      label: tod(plan.notifyUntil),
                      icon: Icons.wb_sunny_rounded,
                      color: accent,
                      onPressed: () async {
                        final t =
                            await pickTime(context, initial: plan.notifyUntil, help: 'NOTIFY UNTIL', accent: accent);
                        if (t != null) ctrl.updateElderly((e) => e.copyWith(notifyUntil: t));
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Text('LAST NIGHT', style: AppText.label),
              const SizedBox(height: 8),
              if (notices.isEmpty)
                const EmptyLine('Nothing would have been sent.', icon: Icons.notifications_none_rounded)
              else
                for (final n in notices) NoticeTile(n),
              const Hint('Shows what would be sent. Push delivery to caregivers needs the notification backend. '
                  'NUVIA is not a fall or emergency detector; normal bathroom visits may trigger notices.'),
            ],
          ),
        ),

        // MR25
        ProgramCard(
          icon: Icons.insights_rounded,
          title: 'Night-time activity',
          subtitle: 'Compared with your own baseline · sensitivity ${sensitivity.label.toLowerCase()}',
          color: AppColors.sky,
          child: !insight.baselineReady
              ? const EmptyLine('Still learning what is usual for you.', icon: Icons.hourglass_bottom_rounded)
              : insight.flags.isEmpty
                  ? const EmptyLine('Bed exits and restlessness are within your usual range.',
                      icon: Icons.check_circle_outline_rounded)
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (final f in insight.flags)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(f.title,
                                    style: AppText.body(13.5, color: AppColors.amber, weight: FontWeight.w700)),
                                Text(f.evidence, style: AppText.body(12)),
                              ],
                            ),
                          ),
                        const Hint(
                            'Flagged only when the change repeats over several nights, not after a single night.'),
                      ],
                    ),
        ),
      ],
    );
  }
}
