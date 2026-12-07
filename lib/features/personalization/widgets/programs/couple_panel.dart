import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/api/providers.dart';
import '../../../../core/models/sleep_mode.dart';
import '../../../../core/models/sleep_night.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/common.dart';
import '../../logic/mode_insights.dart';
import '../../state/mode_insight_providers.dart';
import '../../state/mode_programs.dart';
import '../../state/personalization_providers.dart';
import 'program_common.dart';

/// Couple mode (MR19–MR22): two sleepers on one mattress, metrics per side,
/// partner disturbances and private-by-default data.
class CouplePanel extends ConsumerWidget {
  const CouplePanel({super.key, required this.mode});
  final SleepMode mode;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.watch(modeProgramsProvider).couple;
    final mine = ref.watch(historyProvider);
    final partner = ref.watch(partnerHistoryProvider);
    final d = ref.watch(disturbanceProvider);
    final insightsOn = ref.watch(modePrefsProvider('couple')).isOn('Partner disturbance insights');
    final ctrl = ref.read(modeProgramsProvider.notifier);
    final accent = mode.colors.first;

    return Column(
      children: [
        // MR19
        ProgramCard(
          icon: Icons.people_alt_rounded,
          title: 'Two sleepers, one mattress',
          subtitle: c.hasPartner
              ? 'You: ${_side(c.mySide)} · ${c.partnerName}: ${_side(c.partnerSide)}'
              : 'Add your partner\'s profile',
          color: accent,
          action: c.hasPartner ? 'Edit' : 'Add',
          onAction: () => _editPartner(context, ref, c),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Your side of the bed', style: AppText.label),
              const SizedBox(height: 8),
              SegmentedPill(
                options: const ['Left', 'Right'],
                index: c.mySide.index,
                onChanged: (i) => ctrl.updateCouple((x) => x.copyWith(mySide: BedSide.values[i])),
              ),
              const Hint('The 12 pressure channels are split down the middle, so each side gets its own results.'),
            ],
          ),
        ),

        // MR20
        if (c.hasPartner)
          ProgramCard(
            icon: Icons.splitscreen_rounded,
            title: 'Last night, side by side',
            color: AppColors.pink,
            badge: const EstimateBadge(),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: _SideColumn(title: 'You', night: mine.isEmpty ? null : mine.first, color: accent)),
                const SizedBox(width: 12),
                Expanded(
                  child: c.partnerShares
                      ? _SideColumn(
                          title: c.partnerName,
                          night: partner.isEmpty ? null : partner.first,
                          color: AppColors.lilac,
                          demo: true)
                      : _PrivateColumn(name: c.partnerName),
                ),
              ],
            ),
          ),

        // MR21
        if (c.hasPartner)
          ProgramCard(
            icon: Icons.swap_vert_rounded,
            title: 'Partner disturbances',
            subtitle: 'Last ${d.nights} nights',
            color: AppColors.amber,
            badge: const DemoBadge(),
            child: !insightsOn
                ? const EmptyLine('Turned off in mode settings.', icon: Icons.toggle_off_rounded)
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      InfoLine('Your wake-ups', '${d.wakeUps}'),
                      InfoLine('Right after partner movement', '${d.afterMovement}'),
                      InfoLine('Right after snoring sounds', '${d.afterSnoring}'),
                      Hint(d.wakeUps == 0
                          ? 'No wake-ups to compare.'
                          : '${(d.linked * 100 / d.wakeUps).round()}% of your wake-ups came within 10 minutes of movement or snoring on '
                              'the other side. A possible link, not proof of the cause. Only event times are compared — '
                              'your partner\'s readings are never shown to you without their consent.'),
                    ],
                  ),
          ),

        // MR22
        ProgramCard(
          icon: Icons.lock_rounded,
          title: 'Privacy',
          subtitle: 'Private unless each of you chooses to share',
          color: AppColors.mint,
          child: Column(
            children: [
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: c.iShare,
                onChanged: (v) {
                  ctrl.updateCouple((x) => x.copyWith(iShare: v));
                  showNuviaSnack(
                      context, v ? 'Your nightly summary is shared with your partner' : 'Your data is private again');
                },
                title: Text('Share my nights with my partner',
                    style: AppText.body(13.5, color: AppColors.textHi, weight: FontWeight.w600)),
                subtitle: Text('Score, duration and wake-ups only', style: AppText.body(11.5)),
              ),
              if (c.hasPartner)
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: c.partnerShares,
                  onChanged: (v) => ctrl.updateCouple((x) => x.copyWith(partnerShares: v)),
                  title: Text('${c.partnerName} shares with me',
                      style: AppText.body(13.5, color: AppColors.textHi, weight: FontWeight.w600)),
                  subtitle: Text(
                      'Demo switch — in the real app only ${c.partnerName} can change this from their profile',
                      style: AppText.body(11.5, color: AppColors.amber)),
                ),
            ],
          ),
        ),
      ],
    );
  }

  static String _side(BedSide s) => s == BedSide.left ? 'left' : 'right';

  Future<void> _editPartner(BuildContext context, WidgetRef ref, CouplePlan c) async {
    final name = TextEditingController(text: c.partnerName);
    final saved = await showNuviaSheet<bool>(
      context,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SheetHandle(),
            const SizedBox(height: 16),
            Text("Partner's profile", style: AppText.display(20)),
            const SizedBox(height: 6),
            Text('Their own profile on this mattress. Their data stays private unless they share it.',
                style: AppText.body(13)),
            const SizedBox(height: 14),
            NuviaTextField(
                controller: name,
                label: "Partner's name",
                icon: Icons.person_rounded,
                textCapitalization: TextCapitalization.words),
            const SizedBox(height: 18),
            GradientButton(
                label: 'Save',
                icon: Icons.check_rounded,
                gradient: mode.gradient,
                onPressed: () => Navigator.pop(ctx, true)),
            if (c.hasPartner) ...[
              const SizedBox(height: 8),
              Center(
                child: TextButton(
                  onPressed: () {
                    name.text = '';
                    Navigator.pop(ctx, true);
                  },
                  child:
                      Text('Remove partner', style: AppText.body(13, color: AppColors.coral, weight: FontWeight.w700)),
                ),
              ),
            ],
          ],
        ),
      ),
    );
    if (saved == true) {
      final n = name.text.trim();
      ref
          .read(modeProgramsProvider.notifier)
          .updateCouple((x) => n.isEmpty ? const CouplePlan() : x.copyWith(partnerName: n));
      if (context.mounted) showNuviaSnack(context, n.isEmpty ? 'Partner removed' : '$n added to the other side');
    }
    Future<void>.delayed(const Duration(milliseconds: 600), name.dispose); // after the sheet's close animation
  }
}

class _SideColumn extends StatelessWidget {
  const _SideColumn({required this.title, required this.night, required this.color, this.demo = false});
  final String title;
  final SleepNight? night;
  final Color color;
  final bool demo;

  @override
  Widget build(BuildContext context) {
    final n = night;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppText.body(13.5, color: color, weight: FontWeight.w800)),
        if (n == null)
          Text('No data', style: AppText.body(12))
        else ...[
          Text('${n.score}', style: AppText.display(26)),
          Text('Score', style: AppText.body(11)),
          const SizedBox(height: 6),
          Text(n.durationLabel, style: AppText.body(13, color: AppColors.textHi, weight: FontWeight.w700)),
          Text('${wakeUpsOf(n)} wake-ups · ${n.restlessMoments} restless', style: AppText.body(11.5)),
        ],
        if (demo)
          Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text('Demo data', style: AppText.body(10.5, color: AppColors.amber))),
      ],
    );
  }
}

class _PrivateColumn extends StatelessWidget {
  const _PrivateColumn({required this.name});
  final String name;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppText.body(13.5, color: AppColors.lilac, weight: FontWeight.w800)),
          const SizedBox(height: 8),
          const Icon(Icons.lock_rounded, color: AppColors.textLow),
          const SizedBox(height: 6),
          Text('Private until $name shares', style: AppText.body(12)),
        ],
      );
}
