import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/api/providers.dart';
import '../../../core/models/guardian.dart';
import '../../../core/models/sleep_night.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/glass_card.dart';
import '../../../core/widgets/motion.dart';
import '../../../core/widgets/night_charts.dart';
import '../../../core/widgets/score_ring.dart';
import '../../../core/widgets/sensor_chart.dart';
import '../data/night_analytics.dart';
import '../widgets/empty_history.dart';
import '../widgets/fsr_night_card.dart';
import '../widgets/hypnogram.dart';
import '../widgets/metric_toggle_chart.dart';
import '../widgets/night_events_card.dart';
import '../widgets/night_factors_card.dart';
import '../widgets/night_strip.dart';
import '../widgets/usual_range_card.dart';

/// Where each sensor sits, shown under its chart so every number has a source.
const _sources = {
  'ADXL355': 'Motion sensor under the mattress',
  'FSR': 'Pressure sensors in the topper',
  'INMP441': 'Microphone in the mattress',
  'SHT31': 'Climate sensor',
  'SGP30': 'Air-quality sensor',
};

class DayView extends ConsumerWidget {
  const DayView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final nights = ref.watch(historyProvider);
    if (nights.isEmpty) return const EmptyHistory();
    final idx = ref.watch(selectedNightProvider).clamp(0, nights.length - 1);
    final night = nights[idx];
    final schedule = ref.watch(scheduleProvider);
    final journal = journalFor(night, ref.watch(journalProvider));

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(0, 16, 0, 130),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          NightStrip(
            nights: nights,
            selected: idx,
            onSelect: (i) => ref.read(selectedNightProvider.notifier).state = i,
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 400),
              transitionBuilder: (child, a) => FadeTransition(opacity: a, child: child),
              child: NightReport(
                key: ValueKey(night.date),
                night: night,
                baseline: baselineFor(nights, idx),
                alerts: alertsDuring(night, ref.watch(alertsProvider)),
                factors: nightFactors(
                  night,
                  goalHours: ref.watch(sleepGoalProvider),
                  plannedBed: eveningOf(schedule.bedtime.hour, schedule.bedtime.minute),
                  journal: journal,
                ),
                hasJournal: journal != null,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class NightReport extends StatelessWidget {
  const NightReport({
    super.key,
    required this.night,
    required this.baseline,
    required this.alerts,
    required this.factors,
    required this.hasJournal,
  });

  final SleepNight night;
  final NightBaseline baseline;
  final List<GuardianAlert> alerts;
  final List<NightFactor> factors;
  final bool hasJournal;

  @override
  Widget build(BuildContext context) {
    String x(int i) => hhmm(night.bedtime.add(Duration(minutes: i * 10)));
    var step = 0;
    Duration next() => stagger(step++);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 12),
        FadeSlideIn(delay: next(), child: _ScoreCard(night: night, baseline: baseline)),
        const SizedBox(height: 14),
        FadeSlideIn(
          delay: next(),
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
                Text(
                  'From movement, heart rate & body pressure · tap to inspect',
                  style: AppText.body(11, color: AppColors.textLow),
                ),
                const SizedBox(height: 36),
                Hypnogram(night: night, events: [for (final a in alerts) a.time]),
              ],
            ),
          ),
        ),
        if (alerts.isNotEmpty) ...[
          const SizedBox(height: 14),
          FadeSlideIn(delay: next(), child: NightEventsCard(alerts: alerts)),
        ],
        const SizedBox(height: 14),
        FadeSlideIn(delay: next(), child: UsualRangeCard(baseline: baseline)),
        const SizedBox(height: 14),
        FadeSlideIn(delay: next(), child: NightFactorsCard(factors: factors, hasJournal: hasJournal)),
        FadeSlideIn(
          delay: next(),
          child: const SectionHeader('Sensor details', padding: EdgeInsets.fromLTRB(4, 26, 4, 0)),
        ),
        _section(next(), 'ADXL355', NightVitalCard(
          night: night,
          title: 'Heart rate',
          values: night.heartRate,
          unit: 'bpm',
          colors: const [AppColors.coral, AppColors.pink],
          minY: 40,
          maxY: 90,
        )),
        _section(next(), 'ADXL355', NightVitalCard(
          night: night,
          title: 'Breathing rate',
          values: night.respiration,
          unit: '/min',
          colors: const [AppColors.sky, AppColors.lavender],
          minY: 8,
          maxY: 24,
          interval: 4,
        )),
        _section(next(), 'ADXL355', Column(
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
              xLabel: x,
              series: [ChartSeries('Movement', night.movement, AppColors.lilac)],
            ),
          ],
        )),
        _section(next(), 'INMP441', Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Sound & snoring', style: AppText.display(16)),
            const SizedBox(height: 8),
            Wrap(spacing: 6, runSpacing: 6, children: [
              ChipTag('${night.snoreEvents} ${night.snoreEvents == 1 ? 'snore' : 'snores'}', color: AppColors.mic),
              ChipTag('${night.coughEvents} ${night.coughEvents == 1 ? 'cough' : 'coughs'}', color: AppColors.pink),
              ChipTag('avg ${night.soundAvg.round()} dB', color: AppColors.lavender),
            ]),
            const SizedBox(height: 12),
            SensorLineChart(
              animate: true,
              unit: 'dB',
              threshold: 45,
              thresholdLabel: 'snore level',
              xLabel: x,
              series: [ChartSeries('dB', night.soundDb, AppColors.mic)],
            ),
          ],
        )),
        _section(next(), 'SHT31', MetricToggleChart(
          title: 'Room climate',
          xLabel: x,
          metrics: [
            ToggleMetric('Temperature', night.temperature, AppColors.sht, '°C', decimals: 1),
            ToggleMetric('Humidity', night.humidity, AppColors.teal, '%'),
          ],
        )),
        _section(next(), 'SGP30', MetricToggleChart(
          title: 'Air quality',
          xLabel: x,
          metrics: [
            ToggleMetric('TVOC', night.tvoc, AppColors.sgp, 'ppb', threshold: 220, thresholdLabel: 'good below'),
            ToggleMetric('eCO₂', night.eco2, AppColors.sky, 'ppm', threshold: 1000, thresholdLabel: 'stuffy above'),
          ],
        )),
        _section(next(), 'FSR', FsrNightCard(night: night)),
      ],
    );
  }

  Widget _section(Duration delay, String part, Widget child) {
    final info = kSensors.firstWhere((s) => s.part == part, orElse: () => kSensors.first);
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: FadeSlideIn(
        delay: delay,
        child: GlassCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              child,
              const SizedBox(height: 14),
              Row(
                children: [
                  Icon(info.icon, size: 13, color: info.color),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      _sources[part] ?? info.name,
                      style: AppText.body(11, color: AppColors.textLow, weight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ScoreCard extends StatelessWidget {
  const _ScoreCard({required this.night, required this.baseline});
  final SleepNight night;
  final NightBaseline baseline;

  @override
  Widget build(BuildContext context) {
    final d = night.date;
    final usual = baseline.row('score');
    final delta = usual == null ? null : night.score - usual.range.median;
    return GlassCard(
      glow: AppColors.score(night.score),
      child: Column(
        children: [
          Row(
            children: [
              Semantics(
                label: 'Sleep score ${night.score} out of 100, ${night.qualityLabel}',
                excludeSemantics: true,
                child: ScoreRing(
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
              ),
              const SizedBox(width: 18),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${weekdayLong[d.weekday - 1]}, ${d.day} ${monthShort[d.month - 1]}', style: AppText.body(13)),
                    const SizedBox(height: 2),
                    Text(night.qualityLabel, style: AppText.display(24, color: AppColors.score(night.score))),
                    if (delta != null) ...[
                      const SizedBox(height: 4),
                      _UsualChip(delta: delta),
                    ],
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
    );
  }

  /// One plain sentence about the night, from its own numbers.
  static String _verdict(SleepNight n) {
    final deep = n.stageMinutes(SleepStage.deep).round();
    final latency = sleepLatencyMin(n).round();
    final restless = n.restlessMoments;
    final calm = restless <= 3 ? 'a calm night' : '$restless restless moments';
    return 'Fell asleep in about $latency min, $deep min of deep sleep and $calm.';
  }
}

class _UsualChip extends StatelessWidget {
  const _UsualChip({required this.delta});
  final double delta;

  @override
  Widget build(BuildContext context) {
    final d = delta.round();
    final color = d.abs() < 3 ? AppColors.textLow : (d > 0 ? AppColors.mint : AppColors.coral);
    final text = d.abs() < 3 ? 'About your usual' : '${d > 0 ? '+' : '−'}${d.abs()} vs your usual';
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (d.abs() >= 3) ...[
          Icon(d > 0 ? Icons.trending_up_rounded : Icons.trending_down_rounded, size: 15, color: color),
          const SizedBox(width: 4),
        ],
        Flexible(child: Text(text, style: AppText.body(12, color: color, weight: FontWeight.w700))),
      ],
    );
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
