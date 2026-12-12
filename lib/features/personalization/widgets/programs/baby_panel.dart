import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/models/sleep_mode.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/common.dart';
import '../../../../core/widgets/glass_card.dart';
import '../../hub/mode_content.dart';
import '../../logic/mode_insights.dart';
import '../../state/mode_insight_providers.dart';
import '../../state/mode_programs.dart';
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
      padding: const EdgeInsets.all(14),
      radius: 18,
      borderColor: color.withValues(alpha: 0.5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.health_and_safety_rounded, color: color, size: 20),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: AppText.body(11.5, color: AppColors.textHi, height: 1.45))),
        ],
      ),
    );
  }
}

/// Baby & Parent mode (MR27–MR30), for a calm check at a glance: one child
/// profile (name, age and bed setup, the only place the age is set), the
/// child's nights against what is recommended for that age, what you are
/// told about, and your own sleep.
class BabyPanel extends ConsumerStatefulWidget {
  const BabyPanel({super.key, required this.mode});
  final SleepMode mode;

  @override
  ConsumerState<BabyPanel> createState() => _BabyPanelState();
}

class _BabyPanelState extends ConsumerState<BabyPanel> {
  int _night = 0; // 0 = last night

  @override
  Widget build(BuildContext context) {
    final nights = ref.watch(childNightsProvider);
    final i = nights.isEmpty ? 0 : _night.clamp(0, nights.length - 1).toInt();
    return Column(
      children: [
        Padding(padding: const EdgeInsets.only(bottom: 12), child: BabySafetyNotice(color: widget.mode.colors.first)),
        _ChildProfileCard(mode: widget.mode), // MR27 + the shared age
        _ChildNightsCard(mode: widget.mode, selected: i, onSelect: (k) => setState(() => _night = k)), // MR28
        _NotifyCard(mode: widget.mode, index: i), // MR28
        _ParentCard(mode: widget.mode), // MR29
      ],
    );
  }
}

String _childName(BabyPlan p) => p.childName.trim().isEmpty ? 'Your child' : p.childName.trim();

// ───────────────────────── Child profile (MR27) ─────────────────────────

class _ChildProfileCard extends ConsumerWidget {
  const _ChildProfileCard({required this.mode});
  final SleepMode mode;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plan = ref.watch(modeProgramsProvider).baby;
    final ctrl = ref.read(modeProgramsProvider.notifier);
    final accent = mode.colors.first;
    final steps = [plan.childName.trim().isNotEmpty, plan.ownBedConfirmed, plan.childTopperConfirmed];
    final done = steps.where((s) => s).length;
    final (lo, hi) = recommendedSleepHours(plan.ageBand);

    return ProgramCard(
      icon: Icons.child_care_rounded,
      title: plan.childName.trim().isEmpty ? 'Child profile' : "${plan.childName.trim()}'s profile",
      subtitle: plan.setupComplete ? 'Monitoring is on' : 'Finish the steps to start monitoring',
      color: accent,
      badge: ChipTag(plan.setupComplete ? 'Ready' : '$done of 3',
          color: plan.setupComplete ? AppColors.mint : AppColors.amber),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('AGE', style: AppText.label),
          const SizedBox(height: 8),
          SegmentedPill(
            key: const ValueKey('child-age'),
            options: ModeContent.ageBands,
            index: plan.ageBand,
            onChanged: (i) => ctrl.updateBaby((b) => b.copyWith(ageBand: i)),
          ),
          const SizedBox(height: 6),
          Text('Recommended: $lo–$hi h of sleep a day, naps included. Stories and games follow this age too.',
              key: const ValueKey('child-age-hint'), style: AppText.body(11.5, color: AppColors.textLow, height: 1.4)),
          const SizedBox(height: 12),
          Text('SETUP', style: AppText.label),
          const SizedBox(height: 4),
          _Step(
            key: const ValueKey('step-name'),
            done: steps[0],
            label: plan.childName.trim().isEmpty ? "Add your child's name" : 'Name: ${plan.childName.trim()}',
            action: plan.childName.trim().isEmpty ? 'Add' : 'Edit',
            color: accent,
            onTap: () => _editName(context, ref, mode, plan.childName),
          ),
          _Step(
            key: const ValueKey('step-bed'),
            done: steps[1],
            label: "The topper is on the child's own bed or cot",
            color: accent,
            onTap: () => ctrl.updateBaby((b) => b.copyWith(ownBedConfirmed: !b.ownBedConfirmed)),
          ),
          _Step(
            key: const ValueKey('step-topper'),
            done: steps[2],
            label: 'It is the child-sized NUVIA topper',
            color: accent,
            onTap: () => ctrl.updateBaby((b) => b.copyWith(childTopperConfirmed: !b.childTopperConfirmed)),
          ),
          const Hint('Never use NUVIA for a baby sharing an adult bed.'),
        ],
      ),
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({super.key, required this.done, required this.label, required this.color, required this.onTap, this.action});
  final bool done;
  final String label;
  final Color color;
  final VoidCallback onTap;
  final String? action;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        checked: action == null ? done : null,
        label: label,
        excludeSemantics: true,
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              children: [
                Icon(done ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                    size: 22, color: done ? AppColors.mint : AppColors.textLow),
                const SizedBox(width: 10),
                Expanded(child: Text(label, style: AppText.body(13, color: AppColors.textHi, height: 1.3))),
                if (action != null) Text(action!, style: AppText.body(12.5, color: color, weight: FontWeight.w700)),
              ],
            ),
          ),
        ),
      );
}

Future<void> _editName(BuildContext context, WidgetRef ref, SleepMode mode, String current) async {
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
              key: const ValueKey('child-name'),
              controller: name,
              label: 'Name or nickname',
              icon: Icons.child_care_rounded,
              textCapitalization: TextCapitalization.words),
          const SizedBox(height: 18),
          GradientButton(
              key: const ValueKey('child-name-save'),
              label: 'Save',
              icon: Icons.check_rounded,
              gradient: mode.gradient,
              onPressed: () => Navigator.pop(ctx, true)),
        ],
      ),
    ),
  );
  final text = name.text.trim();
  Future<void>.delayed(const Duration(milliseconds: 600), name.dispose); // after the sheet's close animation
  if (saved == true) {
    ref.read(modeProgramsProvider.notifier).updateBaby((b) => b.copyWith(childName: text));
  }
}

// ───────────────────────── The child's nights (MR28) ─────────────────────────

class _ChildNightsCard extends ConsumerWidget {
  const _ChildNightsCard({required this.mode, required this.selected, required this.onSelect});
  final SleepMode mode;
  final int selected;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plan = ref.watch(modeProgramsProvider).baby;
    final nights = ref.watch(childNightsProvider);
    final name = _childName(plan);
    final (lo, hi) = recommendedSleepHours(plan.ageBand);
    final accent = mode.colors.first;

    if (!plan.setupComplete) {
      return ProgramCard(
        icon: Icons.nights_stay_rounded,
        title: "$name's nights",
        color: AppColors.lavender,
        child: const EmptyLine('Nights appear once the profile setup above is complete.', icon: Icons.lock_clock_rounded),
      );
    }
    if (nights.isEmpty) {
      return ProgramCard(
        icon: Icons.nights_stay_rounded,
        title: "$name's nights",
        color: AppColors.lavender,
        child: const EmptyLine('No nights recorded on the child topper yet.', icon: Icons.bedtime_off_rounded),
      );
    }
    final n = nights[selected];
    final hours = n.minutes / 60;
    final inRange = hours >= lo && hours <= hi;

    return ProgramCard(
      icon: Icons.nights_stay_rounded,
      title: "$name's nights",
      subtitle: 'Tap a night to see it below',
      color: AppColors.lavender,
      badge: const DemoBadge(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // The selected night against the range for this age.
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(n.slept, key: const ValueKey('child-slept'), style: AppText.display(24)),
              const SizedBox(width: 8),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(
                    inRange
                        ? 'within $lo–$hi h for ${ModeContent.ageBands[plan.ageBand]}'
                        : '${hours < lo ? 'below' : 'above'} $lo–$hi h for ${ModeContent.ageBands[plan.ageBand]} (naps not counted)',
                    key: const ValueKey('child-range'),
                    style: AppText.body(12, color: inRange ? AppColors.mint : AppColors.amber),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          _RangeBar(hours: hours, lo: lo.toDouble(), hi: hi.toDouble(), color: accent),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(flex: 3, child: Text('NIGHT', style: AppText.label)),
              Expanded(flex: 3, child: Text('SLEPT', style: AppText.label)),
              Expanded(flex: 3, child: Text('WOKE', textAlign: TextAlign.right, style: AppText.label)),
              Expanded(flex: 3, child: Text('OUT OF BED', textAlign: TextAlign.right, style: AppText.label)),
            ],
          ),
          for (final (k, c) in nights.indexed)
            InkWell(
              key: ValueKey('child-night-$k'),
              borderRadius: BorderRadius.circular(8),
              onTap: () => onSelect(k),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 4),
                decoration: BoxDecoration(
                  color: k == selected ? accent.withValues(alpha: 0.14) : null,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: Text(
                          c.date == null
                              ? '—'
                              : k == 0
                                  ? 'Last night'
                                  : '${weekdayShort[c.date!.weekday - 1]} ${c.date!.day}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.body(12, color: k == selected ? AppColors.textHi : AppColors.textMid)),
                    ),
                    Expanded(
                      flex: 3,
                      child: Text(c.slept,
                          style: AppText.body(12.5,
                              color: c.minutes / 60 >= lo ? AppColors.textHi : AppColors.amber, weight: FontWeight.w700)),
                    ),
                    Expanded(
                        flex: 3,
                        child: Text('${c.wakings}', textAlign: TextAlign.right, style: AppText.body(12.5, color: AppColors.textHi))),
                    Expanded(
                        flex: 3,
                        child: Text('${c.bedExits}', textAlign: TextAlign.right, style: AppText.body(12.5, color: AppColors.textHi))),
                  ],
                ),
              ),
            ),
          const Hint('Only age-appropriate measures are shown: no heart rate or breathing values for children.'),
        ],
      ),
    );
  }
}

/// Where the night's sleep falls against the recommended range.
class _RangeBar extends StatelessWidget {
  const _RangeBar({required this.hours, required this.lo, required this.hi, required this.color});
  final double hours;
  final double lo;
  final double hi;
  final Color color;

  static const _max = 18.0;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 14,
        child: LayoutBuilder(builder: (context, c) {
          final w = c.maxWidth;
          final x = (hours / _max).clamp(0.0, 1.0) * w;
          return Stack(
            children: [
              Positioned(
                left: 0,
                right: 0,
                top: 5,
                height: 4,
                child: Container(color: Colors.white.withValues(alpha: 0.08)),
              ),
              Positioned(
                left: lo / _max * w,
                width: (hi - lo) / _max * w,
                top: 3,
                height: 8,
                child: Container(
                    decoration: BoxDecoration(
                        color: AppColors.mint.withValues(alpha: 0.35), borderRadius: BorderRadius.circular(4))),
              ),
              Positioned(
                left: (x - 6).clamp(0.0, w - 12 < 0 ? 0.0 : w - 12).toDouble(),
                top: 1,
                child: Container(
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(color: color, shape: BoxShape.circle, border: Border.all(color: Colors.white)),
                ),
              ),
            ],
          );
        }),
      );
}

// ───────────────────────── What you are told (MR28) ─────────────────────────

class _NotifyCard extends ConsumerWidget {
  const _NotifyCard({required this.mode, required this.index});
  final SleepMode mode;
  final int index;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plan = ref.watch(modeProgramsProvider).baby;
    if (!plan.setupComplete) return const SizedBox.shrink();
    final notices = ref.watch(babyNoticesForNightProvider(index));
    final ctrl = ref.read(modeProgramsProvider.notifier);
    final name = _childName(plan);
    final sent = notices.where((n) => n.wouldSend).length;

    return ProgramCard(
      icon: Icons.notifications_rounded,
      title: 'Tell me when',
      subtitle: '$sent of ${notices.length} would be sent ${index == 0 ? 'last night' : 'that night'}',
      color: AppColors.amber,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Toggle(
            key: const ValueKey('notify-wakings'),
            label: '$name wakes up',
            value: plan.notifyWakings,
            onChanged: (v) => ctrl.updateBaby((b) => b.copyWith(notifyWakings: v)),
          ),
          _Toggle(
            key: const ValueKey('notify-exits'),
            label: '$name leaves the bed',
            value: plan.notifyBedExits,
            onChanged: (v) => ctrl.updateBaby((b) => b.copyWith(notifyBedExits: v)),
          ),
          const SizedBox(height: 8),
          if (notices.isEmpty)
            const EmptyLine('No wakings that night.', icon: Icons.notifications_none_rounded)
          else
            for (final n in notices) NoticeTile(n),
          const Hint('Shows what would be sent: push delivery needs the notification backend.'),
        ],
      ),
    );
  }
}

class _Toggle extends StatelessWidget {
  const _Toggle({super.key, required this.label, required this.value, required this.onChanged});
  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => Row(
        children: [
          Expanded(child: Text(label, style: AppText.body(13.5, color: AppColors.textHi, weight: FontWeight.w600))),
          Switch(value: value, onChanged: onChanged),
        ],
      );
}

// ───────────────────────── Your own sleep (MR29) ─────────────────────────

class _ParentCard extends ConsumerWidget {
  const _ParentCard({required this.mode});
  final SleepMode mode;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plan = ref.watch(modeProgramsProvider).baby;
    final p = ref.watch(parentDisruptionProvider);
    final week = ref.watch(parentWeekProvider).reversed.toList(); // oldest first
    final ctrl = ref.read(modeProgramsProvider.notifier);
    final most = week.fold<int>(1, (a, w) => w.$2 > a ? w.$2 : a);

    return ProgramCard(
      icon: Icons.person_rounded,
      title: 'Your own sleep',
      subtitle: 'Wake-ups per night, from your mattress',
      color: AppColors.pink,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Toggle(
            key: const ValueKey('track-parent'),
            label: 'Track my disruption',
            value: plan.trackParentSleep,
            onChanged: (v) => ctrl.updateBaby((b) => b.copyWith(trackParentSleep: v)),
          ),
          if (plan.trackParentSleep) ...[
            const SizedBox(height: 6),
            if (week.isEmpty)
              const EmptyLine('No nights recorded yet.', icon: Icons.bedtime_off_rounded)
            else
              SizedBox(
                height: 84,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    for (final (d, n) in week)
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            Text('$n', style: AppText.body(10.5, color: AppColors.textHi)),
                            const SizedBox(height: 2),
                            Container(
                              height: 34 * (n == 0 ? 0.06 : n / most),
                              margin: const EdgeInsets.symmetric(horizontal: 6),
                              decoration: BoxDecoration(
                                color: p.ready && n >= p.usualWakeUps + 1 ? AppColors.amber : AppColors.pink,
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(weekdayShort[d.weekday - 1][0], style: AppText.body(10, color: AppColors.textLow)),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            const SizedBox(height: 8),
            Text(
              '${p.avgWakeUps.toStringAsFixed(1)} a night this week · usually ${p.ready ? p.usualWakeUps.toStringAsFixed(1) : 'learning'}',
              key: const ValueKey('parent-summary'),
              style: AppText.body(12.5,
                  color: p.higherThanUsual ? AppColors.amber : AppColors.textHi, weight: FontWeight.w700),
            ),
            if (p.higherThanUsual) const Hint('More broken nights than usual. Taking turns for night wakings can help.'),
          ],
        ],
      ),
    );
  }
}
