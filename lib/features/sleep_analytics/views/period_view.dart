import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/api/providers.dart';
import '../../../core/models/sleep_night.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/glass_card.dart';
import '../../../core/widgets/motion.dart';
import '../../../core/widgets/score_ring.dart';
import '../data/night_analytics.dart';
import '../widgets/calendar_heatmap.dart';
import '../widgets/empty_history.dart';
import '../widgets/hypnogram.dart';
import '../widgets/period_chart.dart';
import '../widgets/sensor_trend_card.dart';
import '../widgets/sleep_window_chart.dart';

String _dayMonth(DateTime d) => '${d.day} ${monthShort[d.month - 1]}';

/// "2 – 8 Dec" or "9 Nov – 8 Dec".
String rangeLabel(DateTime from, DateTime to) =>
    from.month == to.month && from.year == to.year ? '${from.day} – ${_dayMonth(to)}' : '${_dayMonth(from)} – ${_dayMonth(to)}';

/// Week (7 nights) or Month (30 nights).
class PeriodView extends ConsumerStatefulWidget {
  const PeriodView({super.key, required this.days, this.onPickNight});
  final int days;

  /// Opens a night in the Day view (index into the history, 0 = last night).
  final ValueChanged<int>? onPickNight;

  @override
  ConsumerState<PeriodView> createState() => _PeriodViewState();
}

class _PeriodViewState extends ConsumerState<PeriodView> {
  int _metric = 0;

  @override
  Widget build(BuildContext context) {
    final all = ref.watch(historyProvider);
    final days = widget.days;
    final current = all.take(days).toList();
    if (current.isEmpty) return const EmptyHistory();
    final previous = all.skip(days).take(days).toList();
    final chronological = current.reversed.toList();
    final goal = ref.watch(sleepGoalProvider);
    final schedule = ref.watch(scheduleProvider);
    final s = PeriodSummary.of(current, goalHours: goal);
    final range = rangeLabel(current.last.date, current.first.date);

    /// Chronological index (oldest first) → history index (0 = last night).
    void pickChrono(int i) => widget.onPickNight?.call(current.length - 1 - i);

    double avg(List<SleepNight> l, double Function(SleepNight) f) =>
        l.isEmpty ? 0 : l.map(f).reduce((a, b) => a + b) / l.length;
    double? change(double Function(SleepNight) f) => previous.isEmpty ? null : avg(current, f) - avg(previous, f);
    double score(SleepNight n) => n.score.toDouble();
    double asleep(SleepNight n) => n.durationMin.toDouble();
    double eff(SleepNight n) => n.efficiency * 100;
    double restingHr(SleepNight n) => n.hrMin;

    final best = current.reduce((a, b) => a.score >= b.score ? a : b);
    final worst = current.reduce((a, b) => a.score < b.score ? a : b);

    var step = 0;
    Duration next() => stagger(step++);

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 130),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FadeSlideIn(delay: next(), child: _SummaryCard(summary: s, range: range, goalHours: goal, scoreChange: change(score))),
          if (days == 30) ...[
            const SizedBox(height: 14),
            FadeSlideIn(
              delay: next(),
              child: GlassCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(child: Text('Your month', style: AppText.display(16))),
                        Flexible(
                          child: Text(range, overflow: TextOverflow.ellipsis, style: AppText.body(12.5, color: Colors.white)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text('Tap any night to open its report', style: AppText.body(12.5)),
                    const SizedBox(height: 14),
                    CalendarHeatmap(
                      nights: current,
                      selected: ref.watch(selectedNightProvider),
                      onSelect: (i) => widget.onPickNight?.call(i),
                    ),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 14),
          FadeSlideIn(
            delay: next(),
            child: GlassCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(child: Text(_metric == 0 ? 'Sleep score' : 'Hours slept', style: AppText.display(16))),
                      SizedBox(
                        width: 150,
                        child: SegmentedPill(
                          height: 36,
                          options: const ['Score', 'Hours'],
                          index: _metric,
                          onChanged: (i) => setState(() => _metric = i),
                        ),
                      ),
                    ],
                  ),
                  Text('Tap a bar to open that night', style: AppText.body(11, color: AppColors.textLow)),
                  const SizedBox(height: 18),
                  PeriodChart(
                    key: ValueKey('$days-$_metric'),
                    nights: chronological,
                    metric: _metric,
                    goalHours: goal,
                    onPick: pickChrono,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          FadeSlideIn(
            delay: next(),
            child: _ScheduleCard(
              summary: s,
              nights: chronological,
              plannedBed: eveningOf(schedule.bedtime.hour, schedule.bedtime.minute),
              plannedWake: eveningOf(schedule.wake.hour, schedule.wake.minute),
              onPick: pickChrono,
            ),
          ),
          const SizedBox(height: 14),
          FadeSlideIn(delay: next(), child: SensorTrendCard(nights: chronological)),
          const SizedBox(height: 14),
          FadeSlideIn(
            delay: next(),
            child: GlassCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Compared with before', style: AppText.display(16)),
                  Text(
                    previous.isEmpty
                        ? 'No earlier nights to compare with yet'
                        : 'Against the ${previous.length} ${previous.length == 1 ? 'night' : 'nights'} before '
                            '${_dayMonth(current.last.date)}',
                    style: AppText.body(11, color: AppColors.textLow),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(child: _CompareTile(label: 'Avg score', value: avg(current, score).round().toString(), delta: change(score), unit: '')),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _CompareTile(label: 'Avg sleep', value: hoursMinutes(avg(current, asleep)), delta: change(asleep), unit: 'm'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(child: _CompareTile(label: 'Efficiency', value: '${avg(current, eff).round()}%', delta: change(eff), unit: '%')),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _CompareTile(
                          label: 'Resting HR',
                          value: '${avg(current, restingHr).round()} bpm',
                          delta: change(restingHr),
                          unit: '',
                          lowerIsBetter: true,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          FadeSlideIn(
            delay: next(),
            child: GlassCard(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
              child: Column(
                children: [
                  _HighlightRow(
                    icon: Icons.emoji_events_rounded,
                    color: AppColors.mint,
                    title: 'Best night',
                    night: best,
                    onTap: () => widget.onPickNight?.call(current.indexOf(best)),
                  ),
                  if (worst != best) ...[
                    Divider(height: 1, color: Colors.white.withValues(alpha: 0.07)),
                    _HighlightRow(
                      icon: Icons.cloud_rounded,
                      color: AppColors.coral,
                      title: 'Toughest night',
                      night: worst,
                      onTap: () => widget.onPickNight?.call(current.indexOf(worst)),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.summary, required this.range, required this.goalHours, required this.scoreChange});
  final PeriodSummary summary;
  final String range;
  final double goalHours;
  final double? scoreChange;

  @override
  Widget build(BuildContext context) {
    final s = summary;
    final avg = s.avgScore.round();
    final debt = s.sleepDebtMin;
    final ch = scoreChange?.round();
    return GlassCard(
      glow: AppColors.score(avg),
      gradient: LinearGradient(
        colors: [AppColors.violet.withValues(alpha: 0.28), Colors.white.withValues(alpha: 0.05)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Semantics(
                label: 'Average sleep score $avg',
                excludeSemantics: true,
                child: ScoreRing(
                  value: avg / 100,
                  size: 96,
                  stroke: 10,
                  colors: [AppColors.lavender, AppColors.sky, AppColors.score(avg)],
                  centerBuilder: (v) => Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('${(v * 100).round()}', style: AppText.display(26, weight: FontWeight.w700)),
                      Text('AVG', style: AppText.label),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(range, style: AppText.body(13)),
                    const SizedBox(height: 2),
                    Text('${s.nights} ${s.nights == 1 ? 'night' : 'nights'}', style: AppText.display(22)),
                    if (ch != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        ch == 0 ? 'Same score as before' : '${ch > 0 ? '+' : '−'}${ch.abs()} points vs before',
                        style: AppText.body(
                          12,
                          weight: FontWeight.w700,
                          color: ch == 0 ? AppColors.textLow : (ch > 0 ? AppColors.mint : AppColors.coral),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(
              color: AppColors.bgDeep.withValues(alpha: 0.22),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                _Stat(icon: Icons.bedtime_rounded, value: hoursMinutes(s.avgAsleepMin), label: 'Avg sleep'),
                _Stat(icon: Icons.flag_rounded, value: '${s.goalNights}/${s.nights}', label: 'Goal nights'),
                _Stat(
                  icon: Icons.hourglass_bottom_rounded,
                  value: debt < 1 ? 'None' : hoursMinutes(debt),
                  label: 'Sleep debt',
                  color: debt < 1 ? AppColors.mint : (debt > 5 * 60 ? AppColors.coral : null),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Text('YOUR AVERAGE NIGHT', style: AppText.label),
          const SizedBox(height: 10),
          StageShareBar(share: s.stages),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.icon, required this.value, required this.label, this.color});
  final IconData icon;
  final String value, label;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Icon(icon, size: 16, color: color ?? AppColors.textLow),
          const SizedBox(height: 4),
          FittedBox(fit: BoxFit.scaleDown, child: Text(value, style: AppText.display(15, color: color ?? AppColors.textHi))),
          Text(label, style: AppText.body(11.5, color: AppColors.textLow)),
        ],
      ),
    );
  }
}

class _ScheduleCard extends StatelessWidget {
  const _ScheduleCard({required this.summary, required this.nights, required this.plannedBed, required this.plannedWake, required this.onPick});
  final PeriodSummary summary;
  final List<SleepNight> nights; // oldest first
  final int plannedBed, plannedWake;
  final ValueChanged<int> onPick;

  @override
  Widget build(BuildContext context) {
    final s = summary;
    final rhythmColor = s.bedSpread <= 30
        ? AppColors.mint
        : s.bedSpread <= 60
            ? AppColors.amber
            : AppColors.coral;
    Widget stat(String label, double at, double spread) => Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: AppText.label),
              const SizedBox(height: 2),
              Text(clockFromEvening(at), style: AppText.display(18)),
              Text('± ${spread.round()} min', style: AppText.body(11.5, color: AppColors.textLow)),
            ],
          ),
        );
    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text('Sleep schedule', style: AppText.display(16))),
              ChipTag(s.rhythmLabel, color: rhythmColor),
            ],
          ),
          Text('Bedtime to wake-up for each night', style: AppText.body(11, color: AppColors.textLow)),
          const SizedBox(height: 16),
          Semantics(
            label: 'Sleep schedule chart. Average bedtime ${clockFromEvening(s.avgBed)}, '
                'average wake-up ${clockFromEvening(s.avgWake)}.',
            child: SleepWindowChart(nights: nights, plannedBed: plannedBed, plannedWake: plannedWake, onPick: onPick),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              stat('AVG BEDTIME', s.avgBed, s.bedSpread),
              stat('AVG WAKE-UP', s.avgWake, s.wakeSpread),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            s.bedSpread <= 30
                ? 'Your bedtime stays within about half an hour. Keep it up.'
                : 'Keeping bedtime within 30 minutes each night helps your body clock.',
            style: AppText.body(12, height: 1.35),
          ),
        ],
      ),
    );
  }
}

class _HighlightRow extends StatelessWidget {
  const _HighlightRow({required this.icon, required this.color, required this.title, required this.night, required this.onTap});
  final IconData icon;
  final Color color;
  final String title;
  final SleepNight night;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final d = night.date;
    return Semantics(
      button: true,
      label: '$title: ${weekdayLong[d.weekday - 1]} ${_dayMonth(d)}, score ${night.score}. Open report.',
      excludeSemantics: true,
      child: Pressable(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(
            children: [
              IconBubble(icon, color: color, size: 44),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: AppText.body(12.5)),
                    Text('${weekdayShort[d.weekday - 1]} ${_dayMonth(d)} · ${night.score}', style: AppText.display(16)),
                    Text('${night.durationLabel} · in bed at ${hhmm(night.bedtime)}', style: AppText.body(12)),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: AppColors.textLow),
            ],
          ),
        ),
      ),
    );
  }
}

class _CompareTile extends StatelessWidget {
  const _CompareTile({required this.label, required this.value, required this.delta, required this.unit, this.lowerIsBetter = false});
  final String label, value, unit;
  final double? delta;
  final bool lowerIsBetter;

  @override
  Widget build(BuildContext context) {
    final d = delta;
    final flat = d == null || d.abs() < 0.5;
    final up = (d ?? 0) >= 0;
    final good = lowerIsBetter ? !up : up;
    final color = flat ? AppColors.textLow : (good ? AppColors.mint : AppColors.coral);
    final change = d == null
        ? '—'
        : flat
            ? 'No change'
            : '${up ? '+' : '−'}${d.abs().toStringAsFixed(d.abs() < 10 ? 1 : 0)}$unit';
    return Semantics(
      label: '$label $value, ${d == null ? 'no earlier data' : change}',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.04),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.white.withValues(alpha: 0.07)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: AppText.body(12, weight: FontWeight.w700, color: AppColors.textLow)),
            const SizedBox(height: 4),
            FittedBox(fit: BoxFit.scaleDown, child: Text(value, style: AppText.display(18))),
            const SizedBox(height: 4),
            Row(
              children: [
                if (!flat) ...[
                  AnimatedRotation(
                    turns: up ? 0 : 0.5,
                    duration: const Duration(milliseconds: 400),
                    child: Icon(Icons.arrow_upward_rounded, size: 14, color: color),
                  ),
                  const SizedBox(width: 3),
                ],
                Flexible(
                  child: Text(change, overflow: TextOverflow.ellipsis, style: AppText.body(11.5, color: color, weight: FontWeight.w700)),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
