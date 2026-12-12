import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/api/api_client.dart';
import '../../../../core/models/sleep_mode.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/common.dart';
import '../../logic/mode_insights.dart';
import '../../state/mode_insight_providers.dart';
import '../../state/mode_programs.dart';
import '../../state/personalization_providers.dart';
import 'program_common.dart';

/// Athlete mode (MR08–MR10), top to bottom in the order an athlete checks it:
/// how recovered they are, what to train in the next days, how training and
/// recovery moved together, and the training log itself.
class AthletePanel extends StatelessWidget {
  const AthletePanel({super.key, required this.mode});
  final SleepMode mode;

  /// One colour per training level, used in every Athlete card.
  static Color levelColor(TrainingLevel l) => switch (l) {
        TrainingLevel.rest => AppColors.sky,
        TrainingLevel.easy => AppColors.mint,
        TrainingLevel.moderate => AppColors.amber,
        TrainingLevel.hard => AppColors.coral,
      };

  static Color intensityColor(TrainingIntensity i) => levelColor(TrainingLevel.fromIntensity(i));

  static Color recoveryColor(int score) => score >= 75
      ? AppColors.mint
      : score >= 55
          ? AppColors.amber
          : AppColors.coral;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _ReadinessCard(mode: mode), // MR09
        _PlannerCard(mode: mode), // planner built on MR09/MR10
        _LoadRecoveryCard(mode: mode), // MR10
        _TrainingLogCard(mode: mode), // MR08
      ],
    );
  }
}

/// "Demo nights" label: sleep history is mock data until the mattress is connected.
class _DemoNightsLine extends StatelessWidget {
  const _DemoNightsLine();
  @override
  Widget build(BuildContext context) => useMockData
      ? const Padding(padding: EdgeInsets.only(bottom: 10), child: DemoBadge(text: 'Demo nights'))
      : const SizedBox.shrink();
}

// ───────────────────────── Recovery (MR09) ─────────────────────────

class _ReadinessCard extends ConsumerWidget {
  const _ReadinessCard({required this.mode});
  final SleepMode mode;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final r = ref.watch(recoveryProvider);
    final before = ref.watch(previousRecoveryProvider);
    final today = ref.watch(trainingPlanProvider).first;
    final alertsOn = ref.watch(modePrefsProvider('athlete')).isOn('Recovery alerts');
    final accent = mode.colors.first;

    return ProgramCard(
      icon: Icons.bolt_rounded,
      title: 'Recovery',
      subtitle: 'Last night vs your own baseline',
      color: AppColors.amber,
      badge: const EstimateBadge(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _DemoNightsLine(),
          if (!r.available) ...[
            LinearProgressIndicator(
              value: (kMinBaselineNights - r.nightsToGo) / kMinBaselineNights,
              color: accent,
              backgroundColor: Colors.white12,
            ),
            Hint('Learning your baseline: ${r.nightsToGo} more valid nights needed.'),
          ] else ...[
            Row(
              children: [
                _RecoveryRing(score: r.score, label: r.label),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (before != null)
                        _Delta(change: r.score - before.score)
                      else
                        Text('First estimate', style: AppText.body(12)),
                      const SizedBox(height: 8),
                      Text('Today fits', style: AppText.body(11.5, color: AppColors.textLow)),
                      const SizedBox(height: 2),
                      ChipTag(today.suggested.label, color: AthletePanel.levelColor(today.suggested)),
                      if (r.reduced && alertsOn) ...[
                        const SizedBox(height: 6),
                        const ChipTag('Recovery alert', color: AppColors.coral, icon: Icons.battery_alert_rounded),
                      ],
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Text('WHAT MOVED IT', style: AppText.label),
            const SizedBox(height: 6),
            for (final f in r.factors) _FactorBar(f),
            const Hint('An estimate from sleep duration, restlessness, breathing rate and resting heart rate, '
                'each against your own usual. Not a medical measurement.'),
          ],
        ],
      ),
    );
  }
}

class _RecoveryRing extends StatelessWidget {
  const _RecoveryRing({required this.score, required this.label});
  final int score;
  final String label;

  @override
  Widget build(BuildContext context) {
    final color = AthletePanel.recoveryColor(score);
    return Semantics(
      label: 'Recovery estimate $score of 100, $label',
      excludeSemantics: true,
      child: SizedBox(
        width: 96,
        height: 96,
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: score / 100),
          duration: const Duration(milliseconds: 700),
          curve: Curves.easeOutCubic,
          builder: (context, v, _) => Stack(
            alignment: Alignment.center,
            children: [
              SizedBox.expand(
                child: CircularProgressIndicator(
                  value: v,
                  strokeWidth: 9,
                  strokeCap: StrokeCap.round,
                  color: color,
                  backgroundColor: Colors.white.withValues(alpha: 0.08),
                ),
              ),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('$score', key: const ValueKey('recovery-score'), style: AppText.display(28, color: color)),
                  Text(label, style: AppText.body(11, color: color, weight: FontWeight.w700)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Delta extends StatelessWidget {
  const _Delta({required this.change});
  final int change;

  @override
  Widget build(BuildContext context) {
    final up = change > 0;
    final color = change == 0
        ? AppColors.textMid
        : up
            ? AppColors.mint
            : AppColors.coral;
    return Row(
      children: [
        Icon(
            change == 0
                ? Icons.remove_rounded
                : up
                    ? Icons.arrow_upward_rounded
                    : Icons.arrow_downward_rounded,
            size: 15,
            color: color),
        const SizedBox(width: 4),
        Flexible(
          child: Text(
            change == 0 ? 'Same as the night before' : '${up ? '+' : ''}$change vs the night before',
            style: AppText.body(12, color: color, weight: FontWeight.w700),
          ),
        ),
      ],
    );
  }
}

/// One factor as a bar to the right (+, helped) or left (−, held it back).
class _FactorBar extends StatelessWidget {
  const _FactorBar(this.f);
  final RecoveryFactor f;

  static const _max = 16.0; // the largest possible effect

  @override
  Widget build(BuildContext context) {
    final color = f.effect > 0
        ? AppColors.mint
        : f.effect < 0
            ? AppColors.coral
            : AppColors.textLow;
    final share = (f.effect.abs() / _max).clamp(0.0, 1.0).toDouble();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            flex: 5,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(f.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.body(12.5, color: AppColors.textHi, weight: FontWeight.w600)),
                Text(f.value, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.body(11)),
              ],
            ),
          ),
          Expanded(
            flex: 4,
            child: SizedBox(
              height: 8,
              child: Row(
                children: [
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: f.effect < 0 ? _bar(share, color) : const SizedBox.shrink(),
                    ),
                  ),
                  Container(width: 1, height: 12, color: Colors.white24),
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: f.effect > 0 ? _bar(share, color) : const SizedBox.shrink(),
                    ),
                  ),
                ],
              ),
            ),
          ),
          SizedBox(
            width: 32,
            child: Text(
              f.effect == 0
                  ? '±0'
                  : f.effect > 0
                      ? '+${f.effect}'
                      : '${f.effect}',
              textAlign: TextAlign.right,
              style: AppText.body(12, color: color, weight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }

  Widget _bar(double share, Color color) => FractionallySizedBox(
        widthFactor: share == 0 ? 0.02 : share,
        child: Container(decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(4))),
      );
}

// ───────────────────────── Planner ─────────────────────────

/// Today and the next two days as three compact tiles. Tap a tile to see why
/// and change the plan for that day; the choice is saved with the account.
class _PlannerCard extends ConsumerStatefulWidget {
  const _PlannerCard({required this.mode});
  final SleepMode mode;

  @override
  ConsumerState<_PlannerCard> createState() => _PlannerCardState();
}

class _PlannerCardState extends ConsumerState<_PlannerCard> {
  int _selected = 0;

  static TrainingIntensity? _intensity(TrainingLevel l) => switch (l) {
        TrainingLevel.rest => null,
        TrainingLevel.easy => TrainingIntensity.easy,
        TrainingLevel.moderate => TrainingIntensity.moderate,
        TrainingLevel.hard => TrainingIntensity.hard,
      };

  @override
  Widget build(BuildContext context) {
    final plan = ref.watch(trainingPlanProvider);
    final ctrl = ref.read(modeProgramsProvider.notifier);
    final i = _selected.clamp(0, plan.length - 1).toInt();
    final d = plan[i];
    final level = d.chosen ?? d.suggested;
    final accent = widget.mode.colors.first;

    return ProgramCard(
      icon: Icons.event_available_rounded,
      title: 'Training planner',
      subtitle: 'Follows your recovery · tap a day',
      color: accent,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              for (final (k, p) in plan.indexed) ...[
                if (k > 0) const SizedBox(width: 8),
                Expanded(child: _dayTile(k, p)),
              ],
            ],
          ),
          const SizedBox(height: 12),
          Text(d.why, key: const ValueKey('plan-why'), style: AppText.body(12.5, height: 1.4)),
          const SizedBox(height: 10),
          ChoiceChips<TrainingLevel>(
            values: TrainingLevel.values,
            selected: level,
            label: (l) => l == d.suggested ? '${l.label} ✓' : l.label,
            color: AthletePanel.levelColor(level),
            onSelected: (l) => ctrl.planTraining(d.day, l == d.suggested ? null : l.name),
          ),
          if (d.aboveSuggestion)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text('Above the suggestion: keep it lighter if you feel tired.',
                  style: AppText.body(12, color: AppColors.amber, weight: FontWeight.w600)),
            ),
          if (i == 0)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                key: const ValueKey('plan-log-today'),
                onPressed: () {
                  final intensity = _intensity(level);
                  if (intensity == null) {
                    showNuviaSnack(context, 'Rest day: nothing to log. Enjoy it!', icon: Icons.spa_rounded);
                  } else {
                    showTrainingSheet(context, ref, widget.mode, initialIntensity: intensity);
                  }
                },
                icon: Icon(Icons.add_task_rounded, size: 16, color: accent),
                label: Text("Log today's session", style: AppText.body(12.5, color: accent, weight: FontWeight.w700)),
              ),
            ),
          const Hint('✓ marks NUVIA\'s suggestion. General guidance from your sleep data, not coaching or medical advice.'),
        ],
      ),
    );
  }

  Widget _dayTile(int k, PlanDay p) {
    final level = p.chosen ?? p.suggested;
    final color = AthletePanel.levelColor(level);
    final selected = k == _selected;
    final name = k == 0
        ? 'Today'
        : k == 1
            ? 'Tomorrow'
            : weekdayShort[p.day.weekday - 1];
    return Semantics(
      button: true,
      selected: selected,
      label: '$name: ${level.label}${p.chosen != null ? ', your plan' : ', suggested'}',
      excludeSemantics: true,
      child: InkWell(
        key: ValueKey('plan-day-$k'),
        borderRadius: BorderRadius.circular(16),
        onTap: () => setState(() => _selected = k),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
          decoration: BoxDecoration(
            color: color.withValues(alpha: selected ? 0.22 : 0.08),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: color.withValues(alpha: selected ? 0.9 : 0.25), width: selected ? 1.5 : 1),
          ),
          child: Column(
            children: [
              Text(name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.body(11.5, color: AppColors.textMid, weight: FontWeight.w700)),
              const SizedBox(height: 6),
              Icon(_icon(level), size: 20, color: color),
              const SizedBox(height: 4),
              Text(level == TrainingLevel.rest ? 'Rest' : level.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.body(12.5, color: AppColors.textHi, weight: FontWeight.w800)),
              Text(p.chosen != null ? 'Your plan' : 'Suggested',
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.body(10.5, color: AppColors.textLow)),
            ],
          ),
        ),
      ),
    );
  }

  static IconData _icon(TrainingLevel l) => switch (l) {
        TrainingLevel.rest => Icons.spa_rounded,
        TrainingLevel.easy => Icons.directions_walk_rounded,
        TrainingLevel.moderate => Icons.directions_run_rounded,
        TrainingLevel.hard => Icons.local_fire_department_rounded,
      };
}

// ───────────────────────── Training & recovery (MR10) ─────────────────────────

class _LoadRecoveryCard extends ConsumerStatefulWidget {
  const _LoadRecoveryCard({required this.mode});
  final SleepMode mode;

  @override
  ConsumerState<_LoadRecoveryCard> createState() => _LoadRecoveryCardState();
}

class _LoadRecoveryCardState extends ConsumerState<_LoadRecoveryCard> {
  int _days = 7;
  int? _picked; // index of the tapped day

  @override
  Widget build(BuildContext context) {
    final days = ref.watch(loadRecoveryProvider(_days));
    final link = ref.watch(trainingLinkProvider);
    final accent = widget.mode.colors.first;
    final picked = _picked == null || _picked! >= days.length ? days.length - 1 : _picked!;
    final p = days[picked];
    final maxLoad = days.fold<double>(0, (a, d) => d.load > a ? d.load : a);
    final topY = maxLoad <= 0 ? 100.0 : (maxLoad / 50).ceil() * 50.0;
    final hasLoad = maxLoad > 0;
    final hasRecovery = days.any((d) => d.recoveryNext != null);

    return ProgramCard(
      icon: Icons.insights_rounded,
      title: 'Training & recovery',
      subtitle: 'Load each day · recovery the night after',
      color: AppColors.violet,
      action: _days == 7 ? '14 days' : '7 days',
      onAction: () => setState(() {
        _days = _days == 7 ? 14 : 7;
        _picked = null;
      }),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!hasLoad && !hasRecovery)
            const EmptyLine('Log training to see how it moves your recovery.', icon: Icons.bar_chart_rounded)
          else ...[
            Semantics(
              label: 'Training load and next-night recovery, last $_days days',
              child: SizedBox(
                height: 150,
                child: Stack(
                  children: [
                    Positioned.fill(top: 60, child: _loadBars(days, topY, picked)),
                    Positioned.fill(bottom: 92, child: _recoveryLine(days, accent)),
                    // Tap targets over each day.
                    Positioned.fill(
                      child: Row(
                        children: [
                          for (var k = 0; k < days.length; k++)
                            Expanded(
                              child: GestureDetector(
                                key: ValueKey('load-day-$k'),
                                behavior: HitTestBehavior.opaque,
                                onTap: () => setState(() => _picked = k),
                                child: const SizedBox.expand(),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                for (var k = 0; k < days.length; k++)
                  Expanded(
                    child: Text(
                      _days == 7 || k.isEven || k == days.length - 1 ? weekdayShort[days[k].day.weekday - 1][0] : '',
                      textAlign: TextAlign.center,
                      style: AppText.body(10.5,
                          color: k == picked ? AppColors.textHi : AppColors.textLow,
                          weight: k == picked ? FontWeight.w800 : FontWeight.w500),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            _legend(accent),
            const SizedBox(height: 8),
            _pickedLine(p),
          ],
          const SizedBox(height: 12),
          _weekLoad(link),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(child: _mini('After hard days', link.recoveryAfterHard, AppColors.coral)),
              const SizedBox(width: 10),
              Expanded(child: _mini('After light or rest', link.recoveryAfterLight, AppColors.mint)),
            ],
          ),
          Hint(link.recoveryAfterHard == null
              ? 'Hard day = load 90 or more (for example 60 min moderate). Log a few to compare the nights after them.'
              : 'Average recovery estimate the night after. Load = minutes × intensity (easy 1, moderate 1.5, hard 2).'),
        ],
      ),
    );
  }

  Widget _loadBars(List<LoadDay> days, double topY, int picked) => BarChart(
        BarChartData(
          maxY: topY,
          minY: 0,
          alignment: BarChartAlignment.spaceAround,
          gridData: const FlGridData(show: false),
          borderData: FlBorderData(show: false),
          barTouchData: BarTouchData(enabled: false),
          titlesData: const FlTitlesData(show: false),
          barGroups: [
            for (var k = 0; k < days.length; k++)
              BarChartGroupData(
                x: k,
                barRods: [
                  BarChartRodData(
                    toY: days[k].load > 0 ? days[k].load : topY * 0.02,
                    width: _days == 7 ? 16 : 9,
                    borderRadius: BorderRadius.circular(5),
                    color: days[k].top == null
                        ? Colors.white.withValues(alpha: 0.12)
                        : AthletePanel.intensityColor(days[k].top!).withValues(alpha: k == picked ? 1 : 0.7),
                  ),
                ],
              ),
          ],
        ),
      );

  Widget _recoveryLine(List<LoadDay> days, Color accent) {
    final n = days.length;
    return LineChart(
      LineChartData(
        minX: -0.5,
        maxX: n - 0.5,
        minY: 0,
        maxY: 100,
        gridData: const FlGridData(show: false),
        borderData: FlBorderData(show: false),
        titlesData: const FlTitlesData(show: false),
        lineTouchData: const LineTouchData(enabled: false),
        lineBarsData: [
          LineChartBarData(
            spots: [
              for (var k = 0; k < n; k++)
                days[k].recoveryNext == null ? FlSpot.nullSpot : FlSpot(k.toDouble(), days[k].recoveryNext!),
            ],
            isCurved: true,
            curveSmoothness: 0.25,
            color: accent,
            barWidth: 2.5,
            dotData: FlDotData(
              show: true,
              getDotPainter: (s, _, __, ___) => FlDotCirclePainter(
                radius: 3,
                color: AthletePanel.recoveryColor(s.y.round()),
                strokeWidth: 0,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _legend(Color accent) {
    Widget dot(Color c, String t) => Row(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 8, height: 8, decoration: BoxDecoration(color: c, shape: BoxShape.circle)),
          const SizedBox(width: 4),
          Text(t, style: AppText.body(10.5, color: AppColors.textLow)),
        ]);
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 12,
      runSpacing: 4,
      children: [
        dot(accent, 'Recovery (line)'),
        dot(AppColors.mint, 'Easy'),
        dot(AppColors.amber, 'Moderate'),
        dot(AppColors.coral, 'Hard'),
      ],
    );
  }

  Widget _pickedLine(LoadDay d) {
    final recovery = d.recoveryNext == null ? 'no estimate yet' : 'recovery after: ${d.recoveryNext!.round()}';
    final load = d.sessions == 0
        ? 'No training'
        : '${d.sessions} ${d.sessions == 1 ? 'session' : 'sessions'} · load ${d.load.round()}';
    return Container(
      key: const ValueKey('load-picked'),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.05), borderRadius: BorderRadius.circular(12)),
      child: Text('${shortDate(d.day)}: $load · $recovery',
          style: AppText.body(12, color: AppColors.textHi, weight: FontWeight.w600)),
    );
  }

  Widget _weekLoad(TrainingLink link) {
    final ratio = link.loadRatio;
    final color = link.loadSpike ? AppColors.amber : AppColors.mint;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
                child: Text('Load this week',
                    style: AppText.body(12.5, color: AppColors.textHi, weight: FontWeight.w700))),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                ratio == null
                    ? '${link.weekLoad.round()}'
                    : '${link.weekLoad.round()} · ${(ratio * 100).round()}% of usual',
                key: const ValueKey('week-load'),
                textAlign: TextAlign.right,
                style: AppText.body(12.5, color: color, weight: FontWeight.w700),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            // Full bar = 1.5 × a usual week; the spike line sits at 1.3 ×.
            value: ratio == null ? (link.weekLoad > 0 ? 1 : 0) : (ratio / 1.5).clamp(0.0, 1.0).toDouble(),
            minHeight: 6,
            backgroundColor: Colors.white.withValues(alpha: 0.08),
            valueColor: AlwaysStoppedAnimation(color),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          ratio == null
              ? 'A usual week appears after 3 weeks of logged training.'
              : link.loadSpike
                  ? 'Well above a usual week (${link.usualWeekLoad.round()}). Protect sleep and plan an easy day.'
                  : 'Usual week: ${link.usualWeekLoad.round()}.',
          style: AppText.body(11.5, color: link.loadSpike ? AppColors.amber : AppColors.textLow),
        ),
      ],
    );
  }

  Widget _mini(String label, double? value, Color color) => Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withValues(alpha: 0.2)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(value == null ? '—' : '${value.round()}', style: AppText.display(18)),
            Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.body(11)),
          ],
        ),
      );
}

// ───────────────────────── Training log (MR08) ─────────────────────────

class _TrainingLogCard extends ConsumerStatefulWidget {
  const _TrainingLogCard({required this.mode});
  final SleepMode mode;

  @override
  ConsumerState<_TrainingLogCard> createState() => _TrainingLogCardState();
}

class _TrainingLogCardState extends ConsumerState<_TrainingLogCard> {
  bool _all = false;
  static const _shown = 5;

  @override
  Widget build(BuildContext context) {
    final sessions = ref.watch(modeProgramsProvider).training;
    final samples = sessions.where((s) => s.demo).length;
    final rows = _all ? sessions : sessions.take(_shown).toList();
    final ctrl = ref.read(modeProgramsProvider.notifier);
    final accent = widget.mode.colors.first;

    return ProgramCard(
      icon: Icons.fitness_center_rounded,
      title: 'Training log',
      subtitle: sessions.isEmpty
          ? 'Log sessions to link training and sleep'
          : '${sessions.length} ${sessions.length == 1 ? 'session' : 'sessions'} · tap one to edit',
      color: accent,
      action: 'Log',
      onAction: () => showTrainingSheet(context, ref, widget.mode),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (sessions.isEmpty) ...[
            const EmptyLine('No sessions yet.', icon: Icons.directions_run_rounded),
            const SizedBox(height: 6),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                key: const ValueKey('add-samples'),
                onPressed: () {
                  ctrl.addSampleWeeks(ref.read(clockProvider)());
                  showNuviaSnack(context, 'Sample sessions added. Remove them any time.',
                      icon: Icons.science_rounded);
                },
                icon: const Icon(Icons.science_rounded, size: 16, color: AppColors.amber),
                label: Text('Try with sample sessions',
                    style: AppText.body(12.5, color: AppColors.amber, weight: FontWeight.w700)),
              ),
            ),
          ] else ...[
            _header(),
            for (final s in rows) _row(s),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (samples > 0)
                  TextButton.icon(
                    key: const ValueKey('remove-samples'),
                    onPressed: () {
                      ctrl.removeSamples();
                      showNuviaSnack(context, '$samples sample sessions removed', icon: Icons.delete_outline_rounded);
                    },
                    icon: const Icon(Icons.science_rounded, size: 15, color: AppColors.amber),
                    label: Text('Remove samples',
                        style: AppText.body(12, color: AppColors.amber, weight: FontWeight.w700)),
                  ),
                if (sessions.length > _shown)
                  TextButton(
                    key: const ValueKey('log-show-all'),
                    onPressed: () => setState(() => _all = !_all),
                    child: Text(_all ? 'Show fewer' : 'Show all ${sessions.length}',
                        style: AppText.body(12, color: accent, weight: FontWeight.w700)),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _header() => Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Row(
          children: [
            Expanded(flex: 3, child: Text('DATE', style: AppText.label)),
            Expanded(flex: 4, child: Text('SESSION', style: AppText.label)),
            Expanded(flex: 2, child: Text('MIN', textAlign: TextAlign.right, style: AppText.label)),
            Expanded(flex: 2, child: Text('LOAD', textAlign: TextAlign.right, style: AppText.label)),
          ],
        ),
      );

  Widget _row(TrainingSession s) {
    final color = AthletePanel.intensityColor(s.intensity);
    return InkWell(
      key: ValueKey('session-${s.id}'),
      borderRadius: BorderRadius.circular(10),
      onTap: () => showTrainingSheet(context, ref, widget.mode, existing: s),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(border: Border(top: BorderSide(color: Colors.white.withValues(alpha: 0.06)))),
        child: Row(
          children: [
            Expanded(
              flex: 3,
              child: Text(shortDate(s.date),
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.body(12, color: AppColors.textMid)),
            ),
            Expanded(
              flex: 4,
              child: Row(
                children: [
                  Container(width: 8, height: 8, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(s.demo ? '${s.type} (sample)' : s.type,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.body(12.5,
                            color: s.demo ? AppColors.amber : AppColors.textHi, weight: FontWeight.w700)),
                  ),
                ],
              ),
            ),
            Expanded(
              flex: 2,
              child: Text('${s.durationMin}',
                  textAlign: TextAlign.right, style: AppText.body(12.5, color: AppColors.textHi)),
            ),
            Expanded(
              flex: 2,
              child: Text('${s.load.round()}',
                  textAlign: TextAlign.right,
                  style: AppText.body(12.5,
                      color: s.load >= TrainingLink.hardLoad ? AppColors.coral : AppColors.textHi,
                      weight: FontWeight.w700)),
            ),
          ],
        ),
      ),
    );
  }
}

/// Logs a new session, or edits / removes [existing]. Used by the log card
/// and by the planner's "Log today's session".
Future<void> showTrainingSheet(BuildContext context, WidgetRef ref, SleepMode mode,
    {TrainingSession? existing, TrainingIntensity? initialIntensity}) async {
  final today = dayOnly(ref.read(clockProvider)());
  var date = existing?.date ?? today;
  var type = existing?.type ?? TrainingSession.types.first;
  var minutes = existing?.durationMin ?? 60;
  var intensity = existing?.intensity ?? initialIntensity ?? TrainingIntensity.moderate;
  final accent = mode.colors.first;
  final earliest = today.subtract(const Duration(days: 60));

  final result = await showNuviaSheet<String>(
    context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setSheet) {
        final load = (minutes * intensity.factor).round();
        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SheetHandle(),
              const SizedBox(height: 16),
              Text(existing == null ? 'Log training' : 'Edit session', style: AppText.display(20)),
              const SizedBox(height: 14),
              OutlineButtonX(
                key: const ValueKey('session-date'),
                label: date == today ? 'Today · ${shortDate(date)}' : shortDate(date),
                icon: Icons.calendar_today_rounded,
                color: accent,
                onPressed: () async {
                  final d = await pickDate(ctx,
                      initial: date.isBefore(earliest) ? earliest : date,
                      first: date.isBefore(earliest) ? date : earliest,
                      last: today,
                      accent: accent);
                  if (d != null) setSheet(() => date = dayOnly(d));
                },
              ),
              const SizedBox(height: 14),
              Text('TYPE', style: AppText.label),
              const SizedBox(height: 8),
              ChoiceChips<String>(
                values: TrainingSession.types.contains(type) ? TrainingSession.types : [...TrainingSession.types, type],
                selected: type,
                label: (t) => t,
                onSelected: (t) => setSheet(() => type = t),
                color: accent,
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(child: Text('DURATION', style: AppText.label)),
                  Text('$minutes min',
                      key: const ValueKey('session-minutes'),
                      style: AppText.body(13, color: AppColors.textHi, weight: FontWeight.w700)),
                ],
              ),
              Slider(
                key: const ValueKey('session-slider'),
                value: minutes.toDouble().clamp(5, 240).toDouble(),
                min: 5,
                max: 240,
                divisions: 47,
                activeColor: accent,
                label: '$minutes min',
                onChanged: (v) => setSheet(() => minutes = v.round()),
              ),
              Text('INTENSITY', style: AppText.label),
              const SizedBox(height: 8),
              SegmentedPill(
                options: [for (final i in TrainingIntensity.values) i.label],
                index: intensity.index,
                onChanged: (i) => setSheet(() => intensity = TrainingIntensity.values[i]),
              ),
              const SizedBox(height: 10),
              Text('Load: $load${load >= TrainingLink.hardLoad ? ' (hard day)' : ''}',
                  key: const ValueKey('session-load'),
                  style: AppText.body(12.5,
                      color: load >= TrainingLink.hardLoad ? AppColors.coral : AppColors.textMid,
                      weight: FontWeight.w700)),
              const SizedBox(height: 16),
              GradientButton(
                key: const ValueKey('session-save'),
                label: existing == null ? 'Save session' : 'Save changes',
                icon: Icons.check_rounded,
                gradient: mode.gradient,
                onPressed: () => Navigator.pop(ctx, 'save'),
              ),
              if (existing != null)
                Center(
                  child: TextButton.icon(
                    key: const ValueKey('session-delete'),
                    onPressed: () => Navigator.pop(ctx, 'delete'),
                    icon: const Icon(Icons.delete_outline_rounded, size: 18, color: AppColors.coral),
                    label: Text('Remove', style: AppText.body(13, color: AppColors.coral, weight: FontWeight.w700)),
                  ),
                ),
            ],
          ),
        );
      },
    ),
  );

  if (result == null || !context.mounted) return;
  final ctrl = ref.read(modeProgramsProvider.notifier);
  if (result == 'delete' && existing != null) {
    ctrl.removeTraining(existing.id);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text('${existing.type} on ${shortDate(existing.date)} removed'),
        action: SnackBarAction(label: 'Undo', onPressed: () => ctrl.restoreTraining(existing)),
      ));
  } else if (existing == null) {
    ctrl.logTraining(date: date, type: type, minutes: minutes, intensity: intensity);
    showNuviaSnack(context, '$type · $minutes min logged');
  } else {
    ctrl.updateTraining(existing.id, date: date, type: type, minutes: minutes, intensity: intensity);
    showNuviaSnack(context, 'Session updated');
  }
}
