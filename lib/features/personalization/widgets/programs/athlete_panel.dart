import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/models/sleep_mode.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/common.dart';
import '../../../../core/widgets/motion.dart';
import '../../logic/mode_insights.dart';
import '../../state/mode_insight_providers.dart';
import '../../state/mode_programs.dart';
import '../../state/personalization_providers.dart';
import 'program_common.dart';
import 'weekly_chart.dart';

/// Athlete mode (MR08–MR10): training log, nightly recovery estimate and how
/// training load relates to the following night.
class AthletePanel extends ConsumerWidget {
  const AthletePanel({super.key, required this.mode});
  final SleepMode mode;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final r = ref.watch(recoveryProvider);
    final link = ref.watch(trainingLinkProvider);
    final sessions = ref.watch(modeProgramsProvider).training;
    final alertsOn = ref.watch(modePrefsProvider('athlete')).isOn('Recovery alerts');
    final accent = mode.colors.first;
    final scoreColor = !r.available
        ? AppColors.textLow
        : r.score >= 75
            ? AppColors.mint
            : r.score >= 55
                ? AppColors.amber
                : AppColors.coral;

    return Column(
      children: [
        // MR09
        ProgramCard(
          icon: Icons.bolt_rounded,
          title: 'Recovery estimate',
          subtitle: 'Last night vs your personal baseline',
          color: AppColors.amber,
          badge: const EstimateBadge(),
          child: !r.available
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    LinearProgressIndicator(
                      value: (kMinBaselineNights - r.nightsToGo) / kMinBaselineNights,
                      color: accent,
                      backgroundColor: Colors.white12,
                    ),
                    Hint('Learning your baseline: ${r.nightsToGo} more valid nights needed.'),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        AnimatedNumber(
                          value: r.score.toDouble(),
                          decimals: 0,
                          duration: const Duration(milliseconds: 600),
                          style: AppText.display(40, color: scoreColor),
                        ),
                        const SizedBox(width: 8),
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Text(r.label, style: AppText.body(15, color: scoreColor, weight: FontWeight.w700)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    for (final f in r.factors)
                      InfoLine(
                          '${f.label} · ${f.value}',
                          f.effect == 0
                              ? '±0'
                              : f.effect > 0
                                  ? '+${f.effect}'
                                  : '${f.effect}',
                          color: f.effect > 0
                              ? AppColors.mint
                              : f.effect < 0
                                  ? AppColors.coral
                                  : AppColors.textMid),
                    if (r.reduced && alertsOn)
                      const Padding(
                        padding: EdgeInsets.only(top: 8),
                        child: ChipTag('Recovery alert: reduced',
                            color: AppColors.coral, icon: Icons.battery_alert_rounded),
                      ),
                    const Hint(
                        'An estimate from sleep duration, restlessness, breathing rate and resting heart rate. Not a medical measurement.'),
                  ],
                ),
        ),

        // Weekly chart: recovery per night (from the same estimate as above).
        WeeklyChartCard(
          title: 'Recovery this week',
          subtitle: 'Estimate per night, 0–100',
          icon: Icons.show_chart_rounded,
          days: ref.watch(weeklyRecoveryProvider),
          color: accent,
          unit: '',
          maxY: 100,
          isGood: (v) => v >= 55,
          badge: const EstimateBadge(),
          emptyText: 'Your weekly recovery appears once NUVIA has learned your baseline.',
          footnote: 'Amber bars: reduced recovery (under 55).',
        ),

        // Recovery-based training planner.
        _PlannerCard(mode: mode, onLog: (level) => _logSession(context, ref, initial: level)),

        // MR08
        ProgramCard(
          icon: Icons.fitness_center_rounded,
          title: 'Training log',
          subtitle: sessions.isEmpty ? 'Log sessions to link training and sleep' : '${sessions.length} sessions logged',
          color: accent,
          action: 'Log',
          onAction: () => _logSession(context, ref),
          child: sessions.isEmpty
              ? const EmptyLine('No sessions yet.', icon: Icons.directions_run_rounded)
              : Column(
                  children: [
                    for (final t in sessions.take(5))
                      Row(
                        children: [
                          Expanded(
                            child: Text('${shortDate(t.date)} · ${t.type}',
                                style: AppText.body(13.5, color: AppColors.textHi, weight: FontWeight.w600)),
                          ),
                          Text('${t.durationMin} min · ${t.intensity.label}', style: AppText.body(12.5)),
                          IconButton(
                            tooltip: 'Remove',
                            onPressed: () => ref.read(modeProgramsProvider.notifier).removeTraining(t.id),
                            icon: const Icon(Icons.close_rounded, size: 18, color: AppColors.textLow),
                          ),
                        ],
                      ),
                  ],
                ),
        ),

        // MR10
        ProgramCard(
          icon: Icons.insights_rounded,
          title: 'Training & next night',
          color: AppColors.violet,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              InfoLine('Load this week', link.weekLoad.round().toString()),
              InfoLine('Usual week', link.usualWeekLoad.round().toString()),
              if (link.recoveryAfterHard != null) ...[
                InfoLine('Recovery after hard days', link.recoveryAfterHard!.round().toString(),
                    color: AppColors.amber),
                InfoLine('Recovery after light / rest days', link.recoveryAfterLight?.round().toString() ?? '—'),
              ] else
                const Hint(
                    'Log a few hard sessions (load ≥ 90, e.g. 60 min moderate) to compare the nights after them.'),
              if (link.loadSpike || r.reduced)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    r.reduced
                        ? 'Recovery looks reduced. Consider 30–60 minutes of extra sleep or a lighter session tomorrow.'
                        : 'Your load is well above a usual week. Protect sleep and plan an easy day.',
                    style: AppText.body(13, color: AppColors.amber, height: 1.4),
                  ),
                ),
              const Hint('Load = minutes × intensity (easy 1, moderate 1.5, hard 2).'),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _logSession(BuildContext context, WidgetRef ref, {TrainingIntensity? initial}) async {
    var type = TrainingSession.types.first;
    var minutes = 60;
    var intensity = initial ?? TrainingIntensity.moderate;
    var yesterday = false;
    final accent = mode.colors.first;
    final saved = await showNuviaSheet<bool>(
      context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SheetHandle(),
              const SizedBox(height: 16),
              Text('Log training', style: AppText.display(20)),
              const SizedBox(height: 14),
              SegmentedPill(
                  options: const ['Today', 'Yesterday'],
                  index: yesterday ? 1 : 0,
                  onChanged: (i) => setState(() => yesterday = i == 1)),
              const SizedBox(height: 14),
              Text('Type', style: AppText.label),
              const SizedBox(height: 8),
              ChoiceChips<String>(
                  values: TrainingSession.types,
                  selected: type,
                  label: (t) => t,
                  onSelected: (t) => setState(() => type = t),
                  color: accent),
              const SizedBox(height: 14),
              Text('Duration', style: AppText.label),
              const SizedBox(height: 8),
              ChoiceChips<int>(
                  values: const [20, 30, 45, 60, 90, 120],
                  selected: minutes,
                  label: (m) => '$m min',
                  onSelected: (m) => setState(() => minutes = m),
                  color: accent),
              const SizedBox(height: 14),
              Text('Intensity', style: AppText.label),
              const SizedBox(height: 8),
              SegmentedPill(
                options: [for (final i in TrainingIntensity.values) i.label],
                index: intensity.index,
                onChanged: (i) => setState(() => intensity = TrainingIntensity.values[i]),
              ),
              const SizedBox(height: 18),
              GradientButton(
                  label: 'Save session',
                  icon: Icons.check_rounded,
                  gradient: mode.gradient,
                  onPressed: () => Navigator.pop(ctx, true)),
            ],
          ),
        ),
      ),
    );
    if (saved != true) return;
    final date = DateTime.now().subtract(Duration(days: yesterday ? 1 : 0));
    ref.read(modeProgramsProvider.notifier).logTraining(date: date, type: type, minutes: minutes, intensity: intensity);
    if (context.mounted) showNuviaSnack(context, '$type · $minutes min logged');
  }
}

/// Recovery-based training planner: today and the next two days, worked out
/// from the recovery estimate, recent sessions and this week's load. The
/// user can plan a different level per day; it is saved with the account.
class _PlannerCard extends ConsumerWidget {
  const _PlannerCard({required this.mode, required this.onLog});
  final SleepMode mode;
  final void Function(TrainingIntensity level) onLog;

  static TrainingIntensity? _intensity(TrainingLevel l) => switch (l) {
        TrainingLevel.rest => null,
        TrainingLevel.easy => TrainingIntensity.easy,
        TrainingLevel.moderate => TrainingIntensity.moderate,
        TrainingLevel.hard => TrainingIntensity.hard,
      };

  static Color _color(TrainingLevel l) => switch (l) {
        TrainingLevel.rest => AppColors.sky,
        TrainingLevel.easy => AppColors.mint,
        TrainingLevel.moderate => AppColors.amber,
        TrainingLevel.hard => AppColors.coral,
      };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plan = ref.watch(trainingPlanProvider);
    final ctrl = ref.read(modeProgramsProvider.notifier);
    final accent = mode.colors.first;

    return ProgramCard(
      icon: Icons.event_available_rounded,
      title: 'Training planner',
      subtitle: 'Follows your recovery estimate',
      color: accent,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final (i, d) in plan.indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                            i == 0
                                ? 'Today'
                                : i == 1
                                    ? 'Tomorrow'
                                    : shortDate(d.day),
                            style: AppText.body(14, color: AppColors.textHi, weight: FontWeight.w800)),
                      ),
                      ChipTag('Suggested: ${d.suggested.label}', color: _color(d.suggested)),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(d.why, style: AppText.body(12, height: 1.4)),
                  const SizedBox(height: 8),
                  ChoiceChips<TrainingLevel>(
                    values: TrainingLevel.values,
                    selected: d.chosen ?? d.suggested,
                    label: (l) => l == d.suggested && d.chosen == null ? '${l.label} ✓' : l.label,
                    color: _color(d.chosen ?? d.suggested),
                    onSelected: (l) => ctrl.planTraining(d.day, l == d.suggested ? null : l.name),
                  ),
                  if (d.aboveSuggestion)
                    const Padding(
                      padding: EdgeInsets.only(top: 6),
                      child: Text('Above the suggestion — keep it lighter if you feel tired.',
                          style: TextStyle(color: AppColors.amber, fontSize: 12, fontWeight: FontWeight.w600)),
                    ),
                  if (i == 0)
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton.icon(
                        onPressed: () {
                          final level = _intensity(d.chosen ?? d.suggested);
                          if (level == null) {
                            showNuviaSnack(context, 'Rest day — nothing to log. Enjoy it!', icon: Icons.spa_rounded);
                          } else {
                            onLog(level);
                          }
                        },
                        icon: Icon(Icons.check_circle_outline_rounded, size: 16, color: accent),
                        label: Text('Log today\'s session',
                            style: AppText.body(12.5, color: accent, weight: FontWeight.w700)),
                      ),
                    ),
                ],
              ),
            ),
          const Hint('General guidance from your sleep data, not coaching or medical advice. '
              'Tap a level to plan it; tap the suggestion again to go back to it.'),
        ],
      ),
    );
  }
}
