import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/api/api_client.dart';
import '../../../../core/models/sleep_mode.dart';
import '../../../../core/models/sleep_night.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/common.dart';
import '../../logic/mode_insights.dart';
import '../../state/mode_insight_providers.dart';
import '../../state/mode_programs.dart';
import '../../state/personalization_models.dart';
import '../../state/personalization_providers.dart';
import 'program_common.dart';
import 'weekly_chart.dart';

/// Elderly mode (MR23–MR26, CR02), made for reading at a glance: larger text,
/// one night at a time (pick it at the top), the night drawn as a simple line
/// with each time out of bed, then who is told and when, and how this week
/// compares with what is usual. One small health tip at the end.
class ElderlyPanel extends ConsumerStatefulWidget {
  const ElderlyPanel({super.key, required this.mode});
  final SleepMode mode;

  @override
  ConsumerState<ElderlyPanel> createState() => _ElderlyPanelState();
}

class _ElderlyPanelState extends ConsumerState<ElderlyPanel> {
  int _night = 0; // 0 = last night

  @override
  Widget build(BuildContext context) {
    final history = ref.watch(baselineHistoryProvider);
    final count = history.length < 7 ? history.length : 7;
    final i = count == 0 ? 0 : _night.clamp(0, count - 1).toInt();

    return Column(
      children: [
        if (count > 0)
          _NightPicker(
            night: history[i],
            index: i,
            count: count,
            onChange: (k) => setState(() => _night = k),
          ),
        _ExitsCard(mode: widget.mode, index: i), // MR23
        _WeekCard(mode: widget.mode), // MR23 over the week
        _CaregiverCard(mode: widget.mode, index: i), // MR24, MR26, CR02
        _ActivityCard(mode: widget.mode), // MR25
        const _ElderlyTip(),
      ],
    );
  }
}

class _NightPicker extends StatelessWidget {
  const _NightPicker({required this.night, required this.index, required this.count, required this.onChange});
  final SleepNight night;
  final int index;
  final int count;
  final ValueChanged<int> onChange;

  @override
  Widget build(BuildContext context) {
    final label = index == 0 ? 'Last night' : 'Night to ${weekdayLong[night.date.weekday - 1]} ${night.date.day}';
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(18),
        ),
        child: Row(
          children: [
            IconButton(
              key: const ValueKey('night-older'),
              tooltip: 'Earlier night',
              iconSize: 28,
              onPressed: index < count - 1 ? () => onChange(index + 1) : null,
              icon: const Icon(Icons.chevron_left_rounded, color: AppColors.textHi),
            ),
            Expanded(
              child: Text(label,
                  key: const ValueKey('night-label'),
                  textAlign: TextAlign.center,
                  style: AppText.body(16, color: AppColors.textHi, weight: FontWeight.w700)),
            ),
            IconButton(
              key: const ValueKey('night-newer'),
              tooltip: 'Later night',
              iconSize: 28,
              onPressed: index > 0 ? () => onChange(index - 1) : null,
              icon: const Icon(Icons.chevron_right_rounded, color: AppColors.textHi),
            ),
          ],
        ),
      ),
    );
  }
}

// ───────────────────────── Bed exits (MR23) ─────────────────────────

class _ExitsCard extends ConsumerWidget {
  const _ExitsCard({required this.mode, required this.index});
  final SleepMode mode;
  final int index;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final history = ref.watch(baselineHistoryProvider);
    final plan = ref.watch(modeProgramsProvider).elderly;
    if (history.isEmpty) {
      return const ProgramCard(
        icon: Icons.directions_walk_rounded,
        title: 'Times out of bed',
        color: AppColors.amber,
        child: EmptyLine('Nights appear here as the mattress records them.', icon: Icons.bedtime_off_rounded),
      );
    }
    final night = history[index];
    final exits = bedExitsOf(night);

    return ProgramCard(
      icon: Icons.directions_walk_rounded,
      title: 'Times out of bed',
      subtitle: 'In bed ${hhmm(night.bedtime)} – ${hhmm(night.wakeTime)}',
      color: AppColors.amber,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (useMockData)
            const Padding(padding: EdgeInsets.only(bottom: 10), child: DemoBadge(text: 'Demo nights')),
          _NightLine(night: night, exits: exits, limit: plan.noReturnMin),
          const SizedBox(height: 12),
          if (exits.isEmpty)
            const EmptyLine('No times out of bed this night.', icon: Icons.check_circle_outline_rounded)
          else ...[
            Row(
              children: [
                Expanded(child: Text('LEFT', style: AppText.label)),
                Expanded(child: Text('BACK', style: AppText.label)),
                Expanded(child: Text('AWAY', textAlign: TextAlign.right, style: AppText.label)),
              ],
            ),
            for (final e in exits)
              Container(
                padding: const EdgeInsets.symmetric(vertical: 8),
                decoration: BoxDecoration(border: Border(top: BorderSide(color: Colors.white.withValues(alpha: 0.07)))),
                child: Row(
                  children: [
                    Expanded(child: Text(hhmm(e.leftAt), style: AppText.body(16, color: AppColors.textHi, weight: FontWeight.w700))),
                    Expanded(child: Text(hhmm(e.backAt), style: AppText.body(16, color: AppColors.textHi))),
                    Expanded(
                      child: Text('${e.minutes} min',
                          textAlign: TextAlign.right,
                          style: AppText.body(16,
                              color: e.minutes > plan.noReturnMin ? AppColors.coral : AppColors.mint,
                              weight: FontWeight.w800)),
                    ),
                  ],
                ),
              ),
            Hint('Red: longer than your ${plan.noReturnMin}-minute limit.'),
          ],
        ],
      ),
    );
  }
}

/// The night from going to bed to getting up, with each time out of bed.
class _NightLine extends StatelessWidget {
  const _NightLine({required this.night, required this.exits, required this.limit});
  final SleepNight night;
  final List<BedExit> exits;
  final int limit;

  @override
  Widget build(BuildContext context) {
    final total = night.wakeTime.difference(night.bedtime).inMinutes.clamp(1, 24 * 60).toInt();
    return Semantics(
      label: 'Night from ${hhmm(night.bedtime)} to ${hhmm(night.wakeTime)}, '
          '${exits.isEmpty ? 'no times out of bed' : exits.map((e) => 'out at ${hhmm(e.leftAt)} for ${e.minutes} minutes').join(', ')}',
      excludeSemantics: true,
      child: Column(
        children: [
          SizedBox(
            height: 26,
            child: LayoutBuilder(builder: (context, c) {
              final w = c.maxWidth;
              return Stack(
                children: [
                  Positioned(
                    left: 0,
                    right: 0,
                    top: 9,
                    height: 8,
                    child: Container(
                        decoration: BoxDecoration(
                            color: AppColors.lavender.withValues(alpha: 0.35), borderRadius: BorderRadius.circular(4))),
                  ),
                  for (final e in exits)
                    () {
                      final start = e.leftAt.difference(night.bedtime).inMinutes / total;
                      final width = w < 6 ? w : (e.minutes / total * w).clamp(6.0, w).toDouble();
                      final left = (start * w).clamp(0.0, w - width).toDouble();
                      return Positioned(
                        left: left,
                        width: width,
                        top: 3,
                        height: 20,
                        child: Container(
                          decoration: BoxDecoration(
                            color: e.minutes > limit ? AppColors.coral : AppColors.amber,
                            borderRadius: BorderRadius.circular(5),
                          ),
                        ),
                      );
                    }(),
                ],
              );
            }),
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              Text(hhmm(night.bedtime), style: AppText.body(13, color: AppColors.textMid)),
              const Spacer(),
              Text(hhmm(night.wakeTime), style: AppText.body(13, color: AppColors.textMid)),
            ],
          ),
        ],
      ),
    );
  }
}

class _WeekCard extends ConsumerWidget {
  const _WeekCard({required this.mode});
  final SleepMode mode;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final days = ref.watch(weeklyBedExitsProvider);
    final baseline = ref.watch(personalBaselineProvider);
    final usual = baseline.bedExits.median;
    final most = days.fold<double>(0, (m, d) => d.value != null && d.value! > m ? d.value! : m);
    return WeeklyChartCard(
      title: 'Times out of bed this week',
      subtitle: baseline.ready ? 'Usually about ${usual.round()} a night' : 'Per night',
      icon: Icons.bar_chart_rounded,
      days: days,
      color: mode.colors.first,
      unit: '',
      maxY: (most < 3 ? 4 : most + 1).ceilToDouble(),
      isGood: (v) => !baseline.ready || v <= usual + 1,
      emptyText: 'No nights recorded this week.',
      footnote: baseline.ready ? 'Amber: more than one above your usual number.' : null,
    );
  }
}

// ───────────────────────── Caregiver notices (MR24, MR26, CR02) ─────────────────────────

class _CaregiverCard extends ConsumerWidget {
  const _CaregiverCard({required this.mode, required this.index});
  final SleepMode mode;
  final int index;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plan = ref.watch(modeProgramsProvider).elderly;
    final notices = ref.watch(elderlyNoticesForNightProvider(index));
    final caregivers = ref.watch(careContactsProvider)['elderly'] ?? const <CareContact>[];
    final on = ref.watch(modePrefsProvider('elderly')).isOn('Notify family on long bed exit');
    final ctrl = ref.read(modeProgramsProvider.notifier);
    final accent = mode.colors.first;

    return ProgramCard(
      icon: Icons.family_restroom_rounded,
      title: 'Telling your family',
      subtitle: on ? 'If you are not back in bed in time' : 'Turned off in mode settings',
      color: accent,
      action: 'People',
      onAction: () => context.push('/modes/${mode.id}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Who is told.
          if (caregivers.isEmpty)
            const EmptyLine('No one added yet. Tap People to invite family.', icon: Icons.person_add_alt_1_rounded)
          else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final c in caregivers)
                  ChipTag(c.consented ? c.name : '${c.name} (waiting)',
                      color: c.consented ? AppColors.mint : AppColors.amber,
                      icon: c.consented ? Icons.check_circle_rounded : Icons.hourglass_top_rounded),
              ],
            ),
          const SizedBox(height: 14),
          Text('TELL THEM AFTER', style: AppText.label),
          const SizedBox(height: 8),
          ChoiceChips<int>(
            values: ElderlyPlan.noReturnOptions,
            selected: plan.noReturnMin,
            label: (m) => '$m min',
            color: accent,
            onSelected: (m) => ctrl.updateElderly((e) => e.copyWith(noReturnMin: m)),
          ),
          const SizedBox(height: 14),
          Text('ONLY BETWEEN', style: AppText.label),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: OutlineButtonX(
                  key: const ValueKey('notify-from'),
                  label: tod(plan.notifyFrom),
                  icon: Icons.nightlight_round,
                  color: accent,
                  onPressed: () async {
                    final t = await pickTime(context, initial: plan.notifyFrom, help: 'NOTIFY FROM', accent: accent);
                    if (t != null) ctrl.updateElderly((e) => e.copyWith(notifyFrom: t));
                  },
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlineButtonX(
                  key: const ValueKey('notify-until'),
                  label: tod(plan.notifyUntil),
                  icon: Icons.wb_sunny_rounded,
                  color: accent,
                  onPressed: () async {
                    final t = await pickTime(context, initial: plan.notifyUntil, help: 'NOTIFY UNTIL', accent: accent);
                    if (t != null) ctrl.updateElderly((e) => e.copyWith(notifyUntil: t));
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(index == 0 ? 'LAST NIGHT' : 'THIS NIGHT', style: AppText.label),
          const SizedBox(height: 8),
          if (notices.isEmpty)
            const EmptyLine('Nothing would have been sent.', icon: Icons.notifications_none_rounded)
          else
            for (final n in notices) NoticeTile(n),
          const Hint('Shows what would be sent: delivery needs the notification backend. '
              'NUVIA is not a fall or emergency detector.'),
        ],
      ),
    );
  }
}

// ───────────────────────── Compared with usual (MR25) ─────────────────────────

class _ActivityCard extends ConsumerWidget {
  const _ActivityCard({required this.mode});
  final SleepMode mode;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final insight = ref.watch(elderlyInsightProvider);
    final history = ref.watch(baselineHistoryProvider);
    final b = ref.watch(personalBaselineProvider);
    final sensitivity = ref.watch(modeSensitivityProvider('elderly'));
    final recent = history.take(3).toList();
    final flagged = {for (final f in insight.flags) f.title};

    Widget row(String what, List<int> values, double usual, bool flag) => Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(border: Border(top: BorderSide(color: Colors.white.withValues(alpha: 0.07)))),
          child: Row(
            children: [
              Expanded(
                flex: 4,
                child: Text(what, style: AppText.body(14, color: AppColors.textHi, weight: FontWeight.w600)),
              ),
              Expanded(
                flex: 4,
                child: Text(values.join(' · '),
                    textAlign: TextAlign.center,
                    style: AppText.body(14, color: flag ? AppColors.amber : AppColors.textHi, weight: FontWeight.w700)),
              ),
              Expanded(
                flex: 2,
                child: Text('${usual.round()}',
                    textAlign: TextAlign.right, style: AppText.body(14, color: AppColors.textMid)),
              ),
            ],
          ),
        );

    return ProgramCard(
      icon: Icons.insights_rounded,
      title: 'Compared with usual',
      subtitle: 'Last 3 nights · sensitivity ${sensitivity.label.toLowerCase()}',
      color: AppColors.sky,
      child: !insight.baselineReady || recent.isEmpty
          ? const EmptyLine('Still learning what is usual for you.', icon: Icons.hourglass_bottom_rounded)
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(flex: 4, child: Text('', style: AppText.label)),
                    Expanded(flex: 4, child: Text('LAST 3', textAlign: TextAlign.center, style: AppText.label)),
                    Expanded(flex: 2, child: Text('USUAL', textAlign: TextAlign.right, style: AppText.label)),
                  ],
                ),
                row('Out of bed', [for (final n in recent) n.bedExits], b.bedExits.median,
                    flagged.contains('More bed exits than usual')),
                row('Restless', [for (final n in recent) n.restlessMoments], b.restless.median,
                    flagged.contains('More restless than usual')),
                const SizedBox(height: 8),
                Text(
                  insight.flags.isEmpty
                      ? 'All within your usual range.'
                      : insight.flags.map((f) => f.title).join(' · '),
                  key: const ValueKey('activity-summary'),
                  style: AppText.body(14,
                      color: insight.flags.isEmpty ? AppColors.mint : AppColors.amber, weight: FontWeight.w700),
                ),
                const Hint('Flagged only when a change repeats over several nights.'),
              ],
            ),
    );
  }
}

/// One simple health tip at a time.
class _ElderlyTip extends StatefulWidget {
  const _ElderlyTip();

  static const tips = [
    'A short walk in daylight helps you sleep better at night.',
    'Keep a soft night light on the way to the bathroom.',
    'Choose caffeine-free drinks after lunch.',
    'Get up slowly: sit on the edge of the bed for a moment first.',
    'Try to go to bed and get up at the same times each day.',
  ];

  @override
  State<_ElderlyTip> createState() => _ElderlyTipState();
}

class _ElderlyTipState extends State<_ElderlyTip> {
  int _i = 0;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(14, 8, 4, 8),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.05),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          children: [
            const Icon(Icons.favorite_rounded, size: 18, color: AppColors.pink),
            const SizedBox(width: 10),
            Expanded(
              child: Text(_ElderlyTip.tips[_i % _ElderlyTip.tips.length],
                  key: const ValueKey('elderly-tip'),
                  style: AppText.body(14, color: AppColors.textHi, height: 1.4)),
            ),
            IconButton(
              key: const ValueKey('elderly-tip-next'),
              tooltip: 'Next tip',
              onPressed: () => setState(() => _i++),
              icon: const Icon(Icons.chevron_right_rounded, color: AppColors.textMid),
            ),
          ],
        ),
      );
}
