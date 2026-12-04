import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/providers.dart';
import '../../core/widgets/sensor_chart.dart';
import '../../core/models/sleep_night.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/glass_card.dart';
import '../../core/widgets/motion.dart';
import '../../core/widgets/score_ring.dart';
import 'widgets/calendar_heatmap.dart';
import 'widgets/export_sheet.dart';
import 'widgets/fsr_night_card.dart';
import 'widgets/hypnogram.dart';
import 'widgets/sensor_trend_card.dart';
import '../../core/widgets/night_charts.dart';

class HistoryScreen extends ConsumerStatefulWidget {
  const HistoryScreen({super.key});

  @override
  ConsumerState<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends ConsumerState<HistoryScreen> {
  int _view = 0; // 0 day, 1 week, 2 month

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(child: Text('Sleep history', style: AppText.display(26))),
                      CircleIconButton(icon: Icons.ios_share_rounded, onTap: () => showExportSheet(context, range: _view)),
                    ],
                  ),
                  const SizedBox(height: 16),
                  SegmentedPill(
                    options: const ['Day', 'Week', 'Month'],
                    index: _view,
                    onChanged: (i) => setState(() => _view = i),
                  ),
                ],
              ),
            ),
            Expanded(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 450),
                switchInCurve: Curves.easeOutCubic,
                transitionBuilder: (child, a) => FadeTransition(
                  opacity: a,
                  child: SlideTransition(
                    position: Tween(begin: const Offset(0, 0.03), end: Offset.zero).animate(a),
                    child: child,
                  ),
                ),
                child: switch (_view) {
                  0 => const _DayView(key: ValueKey('day')),
                  1 => const _PeriodView(key: ValueKey('week'), days: 7),
                  _ => _PeriodView(
                      key: const ValueKey('month'),
                      days: 30,
                      onPickNight: (i) {
                        ref.read(selectedNightProvider.notifier).state = i;
                        setState(() => _view = 0);
                      },
                    ),
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ───────────────────────── Day ─────────────────────────

class _DayView extends ConsumerWidget {
  const _DayView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final nights = ref.watch(historyProvider);
    if (nights.isEmpty) return const _EmptyHistory();
    final idx = ref.watch(selectedNightProvider).clamp(0, nights.length - 1);
    final night = nights[idx];

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(0, 16, 0, 130),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 78,
            child: ListView.builder(
              reverse: true,
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: math.min(14, nights.length),
              itemBuilder: (context, i) => _DateChip(
                night: nights[i],
                selected: i == idx,
                onTap: () => ref.read(selectedNightProvider.notifier).state = i,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 400),
              transitionBuilder: (child, a) => FadeTransition(opacity: a, child: child),
              child: _NightReport(key: ValueKey(idx), night: night),
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyHistory extends StatelessWidget {
  const _EmptyHistory();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 130),
      children: [
        FadeSlideIn(
          child: GlassCard(
            child: Column(
              children: [
                const IconBubble(Icons.nights_stay_rounded, color: AppColors.lavender, size: 56),
                const SizedBox(height: 14),
                Text('No nights recorded yet', textAlign: TextAlign.center, style: AppText.display(18)),
                const SizedBox(height: 6),
                Text(
                  'Sleep on your NUVIA mattress and your first report will appear here in the morning.',
                  textAlign: TextAlign.center,
                  style: AppText.body(12.5),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _DateChip extends StatelessWidget {
  const _DateChip({required this.night, required this.selected, required this.onTap});
  final SleepNight night;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final d = night.date;
    return Pressable(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOutCubic,
        width: 54,
        margin: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          gradient: selected ? AppColors.aurora : null,
          color: selected ? null : Colors.white.withValues(alpha: 0.05),
          boxShadow: selected ? [BoxShadow(color: AppColors.violet.withValues(alpha: 0.45), blurRadius: 14)] : null,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(weekdayShort[d.weekday - 1], style: AppText.body(11, color: selected ? Colors.white70 : AppColors.textLow, weight: FontWeight.w700)),
            const SizedBox(height: 2),
            Text('${d.day}', style: AppText.display(18, color: Colors.white)),
            const SizedBox(height: 4),
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: selected ? Colors.white : AppColors.score(night.score),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NightReport extends StatelessWidget {
  const _NightReport({super.key, required this.night});
  final SleepNight night;

  @override
  Widget build(BuildContext context) {
    final d = night.date;
    String Function(int) x() => (i) => hhmm(night.bedtime.add(Duration(minutes: i * 10)));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 12),
        FadeSlideIn(
          child: GlassCard(
            glow: AppColors.score(night.score),
            child: Column(
              children: [
                Row(
                  children: [
                    ScoreRing(
                      value: night.score / 100,
                      size: 118,
                      colors: [AppColors.lavender, AppColors.sky, AppColors.score(night.score)],
                      centerBuilder: (v) => Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text('${(v * 100).round()}', style: AppText.display(34, weight: FontWeight.w700)),
                          Text('SCORE', style: AppText.label),
                        ],
                      ),
                    ),
                    const SizedBox(width: 18),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('${weekdayLong[d.weekday - 1]}, ${d.day} ${monthShort[d.month - 1]}', style: AppText.body(13)),
                          const SizedBox(height: 2),
                          Text(night.qualityLabel, style: AppText.display(24, color: AppColors.score(night.score))),
                          const SizedBox(height: 6),
                          Text(_verdict(night), style: AppText.body(12.5, height: 1.4)),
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
                      _Fact(icon: Icons.bedtime_rounded, label: 'Asleep', value: night.durationLabel),
                      _Fact(icon: Icons.speed_rounded, label: 'Efficiency', value: '${(night.efficiency * 100).round()}%'),
                      _Fact(icon: Icons.schedule_rounded, label: 'In bed', value: '${hhmm(night.bedtime)}–${hhmm(night.wakeTime)}'),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        FadeSlideIn(
          delay: stagger(1),
          child: GlassCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(child: Text('Estimated sleep timeline', style: AppText.display(16))),
                    ChipTag('${night.restlessMoments} restless', color: AppColors.amber),
                  ],
                ),
                Text('From movement, heart rate & body pressure', style: AppText.body(11, color: AppColors.textLow)),
                const SizedBox(height: 16),
                Hypnogram(night: night),
              ],
            ),
          ),
        ),
        _section(2, 'ADXL355', AppColors.adxl, 'Heart rate', NightVitalCard(
          night: night,
          title: 'Heart rate',
          values: night.heartRate,
          unit: 'bpm',
          colors: const [AppColors.coral, AppColors.pink],
          minY: 40,
          maxY: 90,
        )),
        _section(3, 'ADXL355', AppColors.adxl, 'Breathing', NightVitalCard(
          night: night,
          title: 'Breathing rate',
          values: night.respiration,
          unit: '/min',
          colors: const [AppColors.sky, AppColors.lavender],
          minY: 8,
          maxY: 24,
          interval: 4,
        )),
        _section(4, 'ADXL355', AppColors.adxl, 'Movement', Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Body movement', style: AppText.display(16)),
            const SizedBox(height: 12),
            SensorLineChart(
              animate: true,
              minY: 0,
              maxY: 1,
              threshold: 0.45,
              thresholdLabel: 'restless',
              xLabel: x(),
              series: [ChartSeries('Movement', night.movement, AppColors.lilac)],
            ),
          ],
        )),
        _section(5, 'INMP441', AppColors.mic, 'Sound', Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Sound & snoring', style: AppText.display(16)),
            const SizedBox(height: 8),
            Wrap(spacing: 6, runSpacing: 6, children: [
              ChipTag('${night.snoreEvents} snores', color: AppColors.mic),
              ChipTag('${night.coughEvents} coughs', color: AppColors.pink),
            ]),
            const SizedBox(height: 12),
            SensorLineChart(
              animate: true,
              unit: 'dB',
              threshold: 45,
              thresholdLabel: 'snore level',
              xLabel: x(),
              series: [ChartSeries('dB', night.soundDb, AppColors.mic)],
            ),
          ],
        )),
        _section(6, 'SHT31', AppColors.sht, 'Climate', Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Expanded(child: Text('Temperature & humidity', style: AppText.display(16))),
              Text('${night.tempAvg.toStringAsFixed(1)}°C · ${night.humidityAvg.round()}%', style: AppText.body(12.5, color: Colors.white)),
            ]),
            const SizedBox(height: 8),
            const Wrap(spacing: 14, children: [LegendDot('°C', AppColors.sht), LegendDot('%RH ÷ 2', AppColors.teal)]),
            const SizedBox(height: 12),
            SensorLineChart(
              animate: true,
              xLabel: x(),
              series: [
                ChartSeries('°C', night.temperature, AppColors.sht, fill: false),
                ChartSeries('%RH/2', night.humidity.map((h) => h / 2).toList(), AppColors.teal, fill: false),
              ],
            ),
          ],
        )),
        _section(7, 'SGP30', AppColors.sgp, 'Air', Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Expanded(child: Text('Air quality', style: AppText.display(16))),
              Text('avg ${night.tvocAvg.round()} ppb TVOC', style: AppText.body(12.5, color: Colors.white)),
            ]),
            const SizedBox(height: 8),
            const Wrap(spacing: 14, children: [LegendDot('TVOC ppb', AppColors.sgp), LegendDot('eCO₂ ÷ 4', AppColors.sky)]),
            const SizedBox(height: 12),
            SensorLineChart(
              animate: true,
              threshold: 220,
              xLabel: x(),
              series: [
                ChartSeries('TVOC', night.tvoc, AppColors.sgp, fill: false),
                ChartSeries('eCO2/4', night.eco2.map((v) => v / 4).toList(), AppColors.sky, fill: false),
              ],
            ),
          ],
        )),
        _section(8, 'FSR', AppColors.fsr, 'Bed', FsrNightCard(night: night)),
      ],
    );
  }

  Widget _section(int i, String sensor, Color color, String tag, Widget child) => Padding(
        padding: const EdgeInsets.only(top: 14),
        child: FadeSlideIn(delay: stagger(i), child: GlassCard(child: child)),
      );

  /// One plain sentence about the night, from its own numbers.
  static String _verdict(SleepNight n) {
    final deep = n.stageMinutes(SleepStage.deep).round();
    final restless = n.restlessMoments;
    final calm = restless <= 3 ? 'a calm night' : '$restless restless moments';
    return '${n.durationLabel} asleep with $deep min of deep sleep and $calm.';
  }
}

/// One fact in the score card's bottom row: icon, value, label.
class _Fact extends StatelessWidget {
  const _Fact({required this.icon, required this.label, required this.value});
  final IconData icon;
  final String label, value;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Icon(icon, size: 16, color: AppColors.textLow),
          const SizedBox(height: 4),
          FittedBox(fit: BoxFit.scaleDown, child: Text(value, style: AppText.display(15))),
          Text(label, style: AppText.body(11.5, color: AppColors.textLow)),
        ],
      ),
    );
  }
}

// ───────────────────────── Week / Month ─────────────────────────

class _PeriodView extends ConsumerStatefulWidget {
  const _PeriodView({super.key, required this.days, this.onPickNight});
  final int days;
  final ValueChanged<int>? onPickNight;

  @override
  ConsumerState<_PeriodView> createState() => _PeriodViewState();
}

class _PeriodViewState extends ConsumerState<_PeriodView> {
  int _metric = 0;

  @override
  Widget build(BuildContext context) {
    final all = ref.watch(historyProvider);
    final days = widget.days;
    final current = all.take(days).toList();
    if (current.isEmpty) return const _EmptyHistory();
    final previous = all.skip(days).take(days).toList();
    final chronological = current.reversed.toList();

    double avg(List<SleepNight> l, double Function(SleepNight) f) =>
        l.isEmpty ? 0 : l.map(f).reduce((a, b) => a + b) / l.length;
    double? change(double now, double before) => previous.isEmpty ? null : now - before;

    final avgScore = avg(current, (n) => n.score.toDouble());
    final prevScore = avg(previous, (n) => n.score.toDouble());
    final avgDur = avg(current, (n) => n.durationMin.toDouble());
    final prevDur = avg(previous, (n) => n.durationMin.toDouble());
    final avgHr = avg(current, (n) => n.hrAvg);
    final prevHr = avg(previous, (n) => n.hrAvg);
    final avgEff = avg(current, (n) => n.efficiency * 100);
    final prevEff = avg(previous, (n) => n.efficiency * 100);
    final best = current.reduce((a, b) => a.score >= b.score ? a : b);
    final bedMinutes = current.map((n) => (n.bedtime.hour * 60 + n.bedtime.minute - 720) % 1440).toList();
    final spread = bedMinutes.reduce((a, b) => a > b ? a : b) - bedMinutes.reduce((a, b) => a < b ? a : b);

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 130),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (days == 30) ...[
            FadeSlideIn(
              child: GlassCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Your month', style: AppText.display(16)),
                    const SizedBox(height: 4),
                    Text('Tap any night to open its report', style: AppText.body(12.5)),
                    const SizedBox(height: 14),
                    CalendarHeatmap(nights: all.take(30).toList(), onSelect: (i) => widget.onPickNight?.call(i)),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
          ],
          FadeSlideIn(
            delay: stagger(1),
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
                  const SizedBox(height: 18),
                  PeriodBarChart(key: ValueKey('$days-$_metric'), nights: chronological, metric: _metric),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          FadeSlideIn(
            delay: stagger(2),
            child: SensorTrendCard(nights: chronological),
          ),
          const SizedBox(height: 14),
          FadeSlideIn(
            delay: stagger(3),
            child: Row(
              children: [
                Expanded(child: _CompareTile(label: 'Avg score', value: avgScore.round().toString(), delta: change(avgScore, prevScore), unit: '')),
                const SizedBox(width: 12),
                Expanded(
                  child: _CompareTile(
                    label: 'Avg sleep',
                    value: '${avgDur ~/ 60}h ${(avgDur % 60).round()}m',
                    delta: change(avgDur, prevDur),
                    unit: 'm',
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          FadeSlideIn(
            delay: stagger(4),
            child: Row(
              children: [
                Expanded(child: _CompareTile(label: 'Efficiency', value: '${avgEff.round()}%', delta: change(avgEff, prevEff), unit: '%')),
                const SizedBox(width: 12),
                Expanded(
                  child: _CompareTile(
                    label: 'Resting HR',
                    value: '${avgHr.round()} bpm',
                    delta: change(avgHr, prevHr),
                    unit: '',
                    lowerIsBetter: true,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          FadeSlideIn(
            delay: stagger(5),
            child: GlassCard(
              gradient: LinearGradient(
                colors: [AppColors.teal.withValues(alpha: 0.18), AppColors.violet.withValues(alpha: 0.08)],
              ),
              child: Row(
                children: [
                  const IconBubble(Icons.emoji_events_rounded, color: AppColors.moon, size: 48),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Best night', style: AppText.body(12.5)),
                        Text(
                          '${weekdayShort[best.date.weekday - 1]} ${best.date.day} ${monthShort[best.date.month - 1]} · ${best.score}',
                          style: AppText.display(17),
                        ),
                        Text('${best.durationLabel} · in bed at ${hhmm(best.bedtime)}', style: AppText.body(12.5)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          FadeSlideIn(
            delay: stagger(6),
            child: GlassCard(
              child: Row(
                children: [
                  const IconBubble(Icons.event_repeat_rounded, color: AppColors.lavender, size: 48),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Bedtime consistency', style: AppText.body(12.5)),
                        Text('Varied by ${spread ~/ 60}h ${spread % 60}m', style: AppText.display(17)),
                        Text(
                          spread <= 30 ? 'Great rhythm — keep it up' : 'Aim to keep it within 30 minutes',
                          style: AppText.body(12.5),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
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
    final up = (d ?? 0) >= 0;
    final good = lowerIsBetter ? !up : up;
    final color = d == null || d.abs() < 0.5 ? AppColors.textLow : (good ? AppColors.mint : AppColors.coral);
    return GlassCard(
      padding: const EdgeInsets.all(14),
      radius: 20,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: AppText.body(12, weight: FontWeight.w700, color: AppColors.textLow)),
          const SizedBox(height: 6),
          Text(value, style: AppText.display(19)),
          const SizedBox(height: 6),
          Row(
            children: [
              if (d != null) ...[
                AnimatedRotation(
                  turns: up ? 0 : 0.5,
                  duration: const Duration(milliseconds: 400),
                  child: Icon(Icons.arrow_upward_rounded, size: 14, color: color),
                ),
                const SizedBox(width: 3),
              ],
              Flexible(
                child: Text(
                  d == null ? 'No earlier data' : '${d.abs().toStringAsFixed(d.abs() < 10 ? 1 : 0)}$unit vs before',
                  overflow: TextOverflow.ellipsis,
                  style: AppText.body(11.5, color: color, weight: FontWeight.w700),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
