import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/models/sleep_mode.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/common.dart';
import '../../state/mode_insight_providers.dart';
import '../../state/personalization_models.dart';
import '../../state/personalization_providers.dart';
import 'program_common.dart';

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
