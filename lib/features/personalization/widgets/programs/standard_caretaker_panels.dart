import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/api/providers.dart';
import '../../../../core/models/sleep_mode.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/common.dart';
import '../../state/mode_insight_providers.dart';
import '../../state/personalization_models.dart';
import '../../state/personalization_providers.dart';
import 'program_common.dart';

/// Standard mode (not described in the SRS mode list): weekly sleep balance
/// against the goal and the bedtime that came with the best nights.
class StandardPanel extends ConsumerWidget {
  const StandardPanel({super.key, required this.mode});
  final SleepMode mode;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(standardInsightProvider);
    final week = ref.watch(scheduleInsightProvider);
    final schedule = ref.watch(scheduleProvider);
    final accent = mode.colors.first;

    return ProgramCard(
      icon: Icons.balance_rounded,
      title: 'Weekly sleep balance',
      subtitle: 'Last ${s.nights} nights vs your goal',
      color: accent,
      badge: const EstimateBadge(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InfoLine('Sleep debt', s.debtMin == 0 ? 'None' : '${s.debtMin ~/ 60}h ${s.debtMin % 60}m',
              color: s.debtMin >= 120 ? AppColors.amber : null),
          InfoLine('Nights reaching the goal', '${week.goalMetNights} of ${week.nights}'),
          InfoLine('Bedtime regularity', '${week.consistency}/100'),
          if (s.bestBedtime != null) ...[
            InfoLine('Best nights started around', tod(s.bestBedtime!), color: AppColors.mint),
            if (tod(s.bestBedtime!) != tod(schedule.bedtime))
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: () {
                    ref
                        .read(personalizationControllerProvider)
                        .setSchedule(SleepSchedule(s.bestBedtime!, schedule.wake));
                    showNuviaSnack(context, 'Bedtime set to ${tod(s.bestBedtime!)}');
                  },
                  icon: Icon(Icons.check_rounded, size: 16, color: accent),
                  label: Text('Use as my bedtime', style: AppText.body(13, color: accent, weight: FontWeight.w700)),
                ),
              ),
          ],
          const Hint('Sleep debt adds up the minutes each night fell short of your goal. A pattern, not a diagnosis.'),
        ],
      ),
    );
  }
}

/// Caretaker mode (CR01–CR04 describe the caretaker role): a limited summary
/// for each person who agreed to share — occupancy, bed exits and alerts,
/// never their physiological data (CR03).
class CaretakerPanel extends ConsumerWidget {
  const CaretakerPanel({super.key, required this.mode});
  final SleepMode mode;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final contacts = ref.watch(careContactsProvider)['caretaker'] ?? const <CareContact>[];
    final people = ref.watch(caretakerOverviewProvider);
    final prefs = ref.watch(modePrefsProvider('caretaker'));
    final criticalOnly = prefs.isOn('Critical alerts only');
    final digest = prefs.isOn('Daily digest');
    final pending = contacts.where((c) => !c.consented).toList();
    final accent = mode.colors.first;

    return Column(
      children: [
        ProgramCard(
          icon: Icons.groups_rounded,
          title: 'People you look after',
          subtitle: 'Occupancy, bed exits and alerts only',
          color: accent,
          badge: people.isEmpty ? null : const DemoBadge(),
          action: 'Manage',
          onAction: () => context.push('/modes/${mode.id}'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (contacts.isEmpty)
                const EmptyLine('Invite someone from Manage. They choose what to share.',
                    icon: Icons.person_add_alt_1_rounded),
              if (people.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Text(
                    criticalOnly
                        ? 'Counting High Priority alerts only (out of bed over 30 min).'
                        : 'Counting all alerts (out of bed over 15 min).',
                    style: AppText.body(11.5, color: AppColors.textLow),
                  ),
                ),
              // Everyone who shares is always listed; the setting only changes which alerts count.
              for (final p in people)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Row(
                    children: [
                      CircleAvatar(
                          radius: 18,
                          backgroundColor: accent.withValues(alpha: 0.25),
                          child: Text(p.contact.initial, style: AppText.display(14))),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(p.contact.name,
                                style: AppText.body(14, color: AppColors.textHi, weight: FontWeight.w700)),
                            Text('${p.bedExits} bed exits · longest ${p.longestExitMin} min', style: AppText.body(12)),
                          ],
                        ),
                      ),
                      Builder(builder: (context) {
                        final n = p.shownAlerts(criticalOnly: criticalOnly);
                        return ChipTag(n > 0 ? '$n alert${n == 1 ? '' : 's'}' : (p.inBed ? 'In bed' : 'Up'),
                            color: n > 0 ? AppColors.amber : AppColors.mint);
                      }),
                    ],
                  ),
                ),
              for (final c in pending)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    children: [
                      const Icon(Icons.hourglass_top_rounded, size: 18, color: AppColors.amber),
                      const SizedBox(width: 10),
                      Expanded(child: Text('${c.name} hasn\'t accepted yet', style: AppText.body(13))),
                      TextButton(
                        onPressed: () {
                          ref.read(careContactsProvider.notifier).simulateAccept('caretaker', c.id);
                          showNuviaSnack(context, 'Demo: ${c.name} accepted');
                        },
                        child: Text('Demo: accept',
                            style: AppText.body(12, color: AppColors.amber, weight: FontWeight.w700)),
                      ),
                    ],
                  ),
                ),
              if (digest && people.isNotEmpty)
                Hint('Daily digest: ${people.length} sharing, '
                    '${people.where((p) => p.shownAlerts(criticalOnly: criticalOnly) > 0).length} with something to check, '
                    '${people.fold<int>(0, (a, p) => a + p.bedExits)} bed exits in total.'),
              const Hint('You never see heart rate, breathing or other physiological data here.'),
            ],
          ),
        ),
      ],
    );
  }
}
