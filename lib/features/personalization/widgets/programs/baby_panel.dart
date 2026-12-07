import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/models/sleep_mode.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/common.dart';
import '../../../../core/widgets/glass_card.dart';
import '../../hub/mode_content.dart';
import '../../state/mode_insight_providers.dart';
import '../../state/personalization_providers.dart';
import 'program_common.dart';

/// The notice required by MR30. Shown in the mode space and mode settings.
class BabySafetyNotice extends StatelessWidget {
  const BabySafetyNotice({super.key, required this.color});
  final Color color;

  static const text = 'Baby/Parent Mode is not a medical device or an infant safety device. '
      'It does not prevent SIDS or any other sleep-related risk. Always follow safe-sleep guidance: '
      'babies sleep on their back, on a firm flat surface, in their own cot.';

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      borderColor: color.withValues(alpha: 0.5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.health_and_safety_rounded, color: color, size: 22),
          const SizedBox(width: 12),
          Expanded(child: Text(text, style: AppText.body(12.5, color: AppColors.textHi, height: 1.5))),
        ],
      ),
    );
  }
}

/// Baby / Parent mode (MR27–MR30): the child's own bed setup, age-appropriate
/// metrics, parent notifications and the parent's own sleep disruption.
class BabyPanel extends ConsumerWidget {
  const BabyPanel({super.key, required this.mode});
  final SleepMode mode;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plan = ref.watch(modeProgramsProvider).baby;
    final child = ref.watch(childNightProvider);
    final notices = ref.watch(babyNoticesProvider);
    final parent = ref.watch(parentDisruptionProvider);
    final ctrl = ref.read(modeProgramsProvider.notifier);
    final accent = mode.colors.first;
    final name = plan.childName.trim().isEmpty ? 'Your child' : plan.childName.trim();

    Widget check(bool value, String label, ValueChanged<bool> onChanged) => CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          activeColor: accent,
          value: value,
          onChanged: (v) => onChanged(v ?? false),
          title: Text(label, style: AppText.body(13, color: AppColors.textHi, height: 1.35)),
        );

    return Column(
      children: [
        // MR30
        Padding(padding: const EdgeInsets.only(bottom: 12), child: BabySafetyNotice(color: accent)),

        // MR27
        ProgramCard(
          icon: Icons.crib_rounded,
          title: "Child's bed setup",
          subtitle: plan.setupComplete ? 'Monitoring is on for $name' : 'Complete all steps to start monitoring',
          color: accent,
          badge: ChipTag(plan.setupComplete ? 'Ready' : 'Not set up',
              color: plan.setupComplete ? AppColors.mint : AppColors.amber),
          action: 'Name',
          onAction: () => _editName(context, ref, plan.childName),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              InfoLine('Child', plan.childName.trim().isEmpty ? 'Add a name' : plan.childName.trim()),
              const SizedBox(height: 8),
              Text("Child's age", style: AppText.label),
              const SizedBox(height: 8),
              SegmentedPill(
                options: ModeContent.ageBands,
                index: plan.ageBand,
                onChanged: (i) => ctrl.updateBaby((b) => b.copyWith(ageBand: i)),
              ),
              check(plan.ownBedConfirmed, "The topper is on the child's own bed or cot",
                  (v) => ctrl.updateBaby((b) => b.copyWith(ownBedConfirmed: v))),
              check(plan.childTopperConfirmed, 'It is the child-sized NUVIA topper',
                  (v) => ctrl.updateBaby((b) => b.copyWith(childTopperConfirmed: v))),
              const Hint('Never use NUVIA for a baby sharing an adult bed.'),
            ],
          ),
        ),

        // MR28
        if (child != null)
          ProgramCard(
            icon: Icons.child_care_rounded,
            title: "$name's night",
            color: AppColors.lavender,
            badge: const DemoBadge(),
            child: Column(
              children: [
                InfoLine('Sleep duration', child.slept),
                InfoLine('Night wakings', '${child.wakings}'),
                InfoLine('Bed exits', '${child.bedExits}'),
                const Hint('Only age-appropriate measures are shown. No heart rate or breathing values for children.'),
              ],
            ),
          ),

        if (plan.setupComplete)
          ProgramCard(
            icon: Icons.notifications_rounded,
            title: 'Tell me when',
            color: AppColors.amber,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: plan.notifyWakings,
                  onChanged: (v) => ctrl.updateBaby((b) => b.copyWith(notifyWakings: v)),
                  title: Text('$name wakes up',
                      style: AppText.body(13.5, color: AppColors.textHi, weight: FontWeight.w600)),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: plan.notifyBedExits,
                  onChanged: (v) => ctrl.updateBaby((b) => b.copyWith(notifyBedExits: v)),
                  title: Text('$name leaves the bed',
                      style: AppText.body(13.5, color: AppColors.textHi, weight: FontWeight.w600)),
                ),
                const SizedBox(height: 6),
                Text('LAST NIGHT', style: AppText.label),
                const SizedBox(height: 8),
                if (notices.isEmpty)
                  const EmptyLine('No wakings to report.', icon: Icons.notifications_none_rounded)
                else
                  for (final n in notices) NoticeTile(n),
                const Hint('Shows what would be sent. Push delivery needs the notification backend.'),
              ],
            ),
          ),

        // MR29
        ProgramCard(
          icon: Icons.person_rounded,
          title: 'Your own sleep',
          subtitle: 'From your mattress',
          color: AppColors.pink,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: plan.trackParentSleep,
                onChanged: (v) => ctrl.updateBaby((b) => b.copyWith(trackParentSleep: v)),
                title: Text('Track my disruption',
                    style: AppText.body(13.5, color: AppColors.textHi, weight: FontWeight.w600)),
              ),
              if (plan.trackParentSleep) ...[
                InfoLine('Wake-ups per night (7 days)', parent.avgWakeUps.toStringAsFixed(1),
                    color: parent.higherThanUsual ? AppColors.amber : null),
                InfoLine('Usually', parent.ready ? parent.usualWakeUps.toStringAsFixed(1) : 'Learning'),
                InfoLine('Awake per night', '${parent.awakeMin} min'),
                if (parent.higherThanUsual)
                  const Hint('More broken nights than usual. Taking turns for night wakings can help.'),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _editName(BuildContext context, WidgetRef ref, String current) async {
    final name = TextEditingController(text: current);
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
            Text("Child's name", style: AppText.display(20)),
            const SizedBox(height: 14),
            NuviaTextField(
                controller: name,
                label: 'Name or nickname',
                icon: Icons.child_care_rounded,
                textCapitalization: TextCapitalization.words),
            const SizedBox(height: 18),
            GradientButton(
                label: 'Save',
                icon: Icons.check_rounded,
                gradient: mode.gradient,
                onPressed: () => Navigator.pop(ctx, true)),
          ],
        ),
      ),
    );
    if (saved == true) {
      ref.read(modeProgramsProvider.notifier).updateBaby((b) => b.copyWith(childName: name.text.trim()));
    }
    Future<void>.delayed(const Duration(milliseconds: 600), name.dispose); // after the sheet's close animation
  }
}
