import 'dart:math' as math;

import '../../../core/models/guardian.dart';
import '../../../core/models/sleep_night.dart';

// Wording rule (SR10, SR17, SR22): values are estimates, links between habits
// and sleep are "possible associations", and nothing here is a diagnosis.

// ───────────────────────── Clock helpers ─────────────────────────

/// Minutes since noon, so evening and after-midnight times stay in order:
/// 23:50 → 710, 00:20 → 740.
int eveningOf(int hour, int minute) => (hour * 60 + minute - 720) % 1440;

int eveningMinutes(DateTime t) => eveningOf(t.hour, t.minute);

/// Back to a clock label: 710 → "23:50".
String clockFromEvening(num evening) {
  final m = (evening.round() + 720) % 1440;
  return '${(m ~/ 60).toString().padLeft(2, '0')}:${(m % 60).toString().padLeft(2, '0')}';
}

/// 437 → "7h 17m", 45 → "45m".
String hoursMinutes(num minutes) {
  final m = minutes.round().abs();
  return m < 60 ? '${m}m' : '${m ~/ 60}h ${m % 60}m';
}

// ───────────────────────── Night details ─────────────────────────

/// Minutes from lying down to the first sleep (the first awake segment).
double sleepLatencyMin(SleepNight n) =>
    n.stages.isNotEmpty && n.stages.first.stage == SleepStage.awake ? n.stages.first.durationMin : 0;

/// Wake-ups after falling asleep. The first awake segment is the time taken
/// to fall asleep, so it isn't counted.
int wakeUpsOf(SleepNight n) => n.stages.skip(1).where((s) => s.stage == SleepStage.awake).length;

/// Share of the time in bed spent in each stage (0..1, adds up to 1).
Map<SleepStage, double> stageShare(Iterable<SleepNight> nights) {
  final minutes = {for (final s in SleepStage.values) s: 0.0};
  for (final n in nights) {
    for (final s in SleepStage.values) {
      minutes[s] = minutes[s]! + n.stageMinutes(s);
    }
  }
  final total = minutes.values.fold(0.0, (a, b) => a + b);
  return {for (final s in SleepStage.values) s: total == 0 ? 0 : minutes[s]! / total};
}

/// Guardian alerts raised while [n] was in bed, oldest first.
List<GuardianAlert> alertsDuring(SleepNight n, List<GuardianAlert> alerts) => [
      for (final a in alerts)
        if (!a.time.isBefore(n.bedtime) && !a.time.isAfter(n.wakeTime)) a
    ]..sort((a, b) => a.time.compareTo(b.time));

/// The journal entry for the day before [n] (habits logged that day).
JournalEntry? journalFor(SleepNight n, List<JournalEntry> journal) {
  final day = n.date.subtract(const Duration(days: 1));
  for (final e in journal) {
    if (e.date.year == day.year && e.date.month == day.month && e.date.day == day.day) return e;
  }
  return null;
}

// ───────────────────────── Personal baseline ─────────────────────────

/// Earlier nights needed before "your usual" is shown. Same default as the
/// personalization baseline (SR13, SR14).
const kMinBaselineNights = 7;

/// How many earlier nights the baseline looks at.
const kBaselineWindow = 28;

/// How far from the median (in robust spreads) still counts as usual.
const kUsualWidth = 1.5;

double medianOf(List<double> values) {
  if (values.isEmpty) return 0;
  final s = [...values]..sort();
  final mid = s.length ~/ 2;
  return s.length.isOdd ? s[mid] : (s[mid - 1] + s[mid]) / 2;
}

enum Trend { typical, higher, lower }

/// Median and scaled median absolute deviation of earlier nights. Robust:
/// one odd night doesn't move it much.
class UsualRange {
  const UsualRange(this.median, this.spread);

  factory UsualRange.of(List<double> values, {double minSpread = 0}) {
    final m = medianOf(values);
    final mad = medianOf([for (final v in values) (v - m).abs()]);
    return UsualRange(m, math.max(mad * 1.4826, minSpread));
  }

  final double median;
  final double spread;

  /// Never below zero: every reading compared here (counts, minutes, rates,
  /// clock times on the evening axis) is zero or more.
  double get low => math.max(0, median - kUsualWidth * spread);
  double get high => median + kUsualWidth * spread;

  Trend trendOf(double x) => x > high
      ? Trend.higher
      : x < low
          ? Trend.lower
          : Trend.typical;
}

/// One reading compared on the "Compared with your usual" card.
class BaselineMetric {
  const BaselineMetric({
    required this.id,
    required this.label,
    required this.read,
    required this.format,
    required this.minSpread,
    this.better = 0,
    this.higherWord = 'Higher than usual',
    this.lowerWord = 'Lower than usual',
  });

  final String id;
  final String label;
  final double Function(SleepNight n) read;
  final String Function(double v) format;

  /// Smallest spread used, so readings that hardly change (counts, whole
  /// minutes) don't flag every small difference.
  final double minSpread;

  /// +1 higher is better, −1 lower is better, 0 neither.
  final int better;
  final String higherWord, lowerWord;
}

String _whole(double v) => v.round().toString();

final kBaselineMetrics = <BaselineMetric>[
  BaselineMetric(id: 'score', label: 'Sleep score', read: (n) => n.score.toDouble(), format: _whole, minSpread: 3, better: 1),
  BaselineMetric(
    id: 'asleep',
    label: 'Time asleep',
    read: (n) => n.durationMin.toDouble(),
    format: hoursMinutes,
    minSpread: 15,
    better: 1,
    higherWord: 'Longer than usual',
    lowerWord: 'Shorter than usual',
  ),
  BaselineMetric(
    id: 'bedtime',
    label: 'Bedtime',
    read: (n) => eveningMinutes(n.bedtime).toDouble(),
    format: clockFromEvening,
    minSpread: 15,
    higherWord: 'Later than usual',
    lowerWord: 'Earlier than usual',
  ),
  BaselineMetric(
    id: 'resting_hr',
    label: 'Resting heart rate',
    read: (n) => n.hrMin,
    format: (v) => '${v.round()} bpm',
    minSpread: 1.5,
    better: -1,
  ),
  BaselineMetric(
    id: 'breathing',
    label: 'Breathing rate',
    read: (n) => n.respAvg,
    format: (v) => '${v.toStringAsFixed(1)} /min',
    minSpread: 0.4,
  ),
  BaselineMetric(
    id: 'restless',
    label: 'Restless moments',
    read: (n) => n.restlessMoments.toDouble(),
    format: _whole,
    minSpread: 1.5,
    better: -1,
    higherWord: 'More than usual',
    lowerWord: 'Fewer than usual',
  ),
  BaselineMetric(
    id: 'awake',
    label: 'Time awake',
    read: (n) => n.awakeMin.toDouble(),
    format: (v) => '${v.round()} min',
    minSpread: 5,
    better: -1,
    higherWord: 'Longer than usual',
    lowerWord: 'Shorter than usual',
  ),
  BaselineMetric(
    id: 'snores',
    label: 'Snoring sounds',
    read: (n) => n.snoreEvents.toDouble(),
    format: _whole,
    minSpread: 3,
    better: -1,
    higherWord: 'More than usual',
    lowerWord: 'Fewer than usual',
  ),
];

class MetricComparison {
  const MetricComparison(this.metric, this.value, this.range);
  final BaselineMetric metric;
  final double value;
  final UsualRange range;

  Trend get trend => range.trendOf(value);

  /// true good, false worse than usual, null typical or neither.
  bool? get isGood {
    if (trend == Trend.typical || metric.better == 0) return null;
    return (trend == Trend.higher) == (metric.better > 0);
  }

  String get trendLabel => switch (trend) {
        Trend.typical => 'Typical',
        Trend.higher => metric.higherWord,
        Trend.lower => metric.lowerWord,
      };
}

class NightBaseline {
  const NightBaseline({required this.nightsUsed, required this.rows});

  /// Earlier nights the baseline learned from.
  final int nightsUsed;
  final List<MetricComparison> rows;

  bool get ready => nightsUsed >= kMinBaselineNights;
  int get nightsToGo => math.max(0, kMinBaselineNights - nightsUsed);
  int get unusual => rows.where((r) => r.trend != Trend.typical).length;

  MetricComparison? row(String id) {
    for (final r in rows) {
      if (r.metric.id == id) return r;
    }
    return null;
  }
}

/// Compares night [index] (0 = last night) with the nights **before** it,
/// never with itself or later nights.
NightBaseline baselineFor(List<SleepNight> history, int index) {
  if (index < 0 || index >= history.length) return const NightBaseline(nightsUsed: 0, rows: []);
  final past = history.skip(index + 1).take(kBaselineWindow).toList();
  if (past.length < kMinBaselineNights) return NightBaseline(nightsUsed: past.length, rows: const []);
  final night = history[index];
  return NightBaseline(
    nightsUsed: past.length,
    rows: [
      for (final m in kBaselineMetrics)
        MetricComparison(m, m.read(night), UsualRange.of([for (final p in past) m.read(p)], minSpread: m.minSpread)),
    ],
  );
}

// ───────────────────────── What may have shaped a night ─────────────────────────

enum FactorLevel { poor, fair, good }

class NightFactor {
  const NightFactor({required this.id, required this.title, required this.value, required this.note, required this.level, this.logged = false});
  final String id;
  final String title;
  final String value;
  final String note;
  final FactorLevel level;

  /// From the user's journal rather than the mattress.
  final bool logged;
}

FactorLevel _level(bool good, bool fair) => good
    ? FactorLevel.good
    : fair
        ? FactorLevel.fair
        : FactorLevel.poor;

/// Sleep habits and bedroom conditions for [n], each rated against a common
/// guideline or the user's own plan. Worst first. [plannedBed] is the planned
/// bedtime on the evening axis ([eveningOf]).
List<NightFactor> nightFactors(SleepNight n, {required double goalHours, int? plannedBed, JournalEntry? journal}) {
  final goalMin = goalHours * 60;
  final short = goalMin - n.durationMin;
  final latency = sleepLatencyMin(n).round();
  final eff = (n.efficiency * 100).round();
  final wakeUps = wakeUpsOf(n);
  final temp = n.tempAvg;
  final hum = n.humidityAvg;
  final tvoc = n.tvocAvg;
  final goalLabel = goalHours == goalHours.roundToDouble() ? '${goalHours.round()}h' : '${goalHours}h';

  final factors = <NightFactor>[
    NightFactor(
      id: 'duration',
      title: 'Sleep vs your goal',
      value: n.durationLabel,
      note: short <= 0 ? 'You reached your $goalLabel goal' : '${hoursMinutes(short)} short of your $goalLabel goal',
      level: _level(short <= 15, short <= 60),
    ),
    NightFactor(
      id: 'latency',
      title: 'Time to fall asleep',
      value: '$latency min',
      note: latency <= 20 ? 'Settled quickly' : 'Under 20 minutes is typical',
      level: _level(latency <= 20, latency <= 30),
    ),
    NightFactor(
      id: 'efficiency',
      title: 'Sleep efficiency',
      value: '$eff%',
      note: eff >= 85 ? 'Most of your time in bed was sleep' : '85% or more is considered good',
      level: _level(eff >= 85, eff >= 75),
    ),
    NightFactor(
      id: 'wakeups',
      title: 'Wake-ups',
      value: '$wakeUps',
      note: n.bedExits == 0
          ? 'You stayed in bed all night'
          : 'Out of bed ${n.bedExits == 1 ? 'once' : '${n.bedExits} times'}',
      level: _level(wakeUps <= 2, wakeUps <= 4),
    ),
    if (plannedBed != null) _bedtimeFactor(n, plannedBed),
    NightFactor(
      id: 'temperature',
      title: 'Room temperature',
      value: '${temp.toStringAsFixed(1)} °C',
      note: temp > 22
          ? 'A cooler room (about 16–22 °C) tends to suit sleep'
          : temp < 16
              ? 'A little cold for most people'
              : 'Within the usual comfortable range',
      level: _level(temp >= 16 && temp <= 22, temp >= 14 && temp <= 24),
    ),
    NightFactor(
      id: 'humidity',
      title: 'Humidity',
      value: '${hum.round()}%',
      note: hum < 40
          ? 'Dry air can irritate the throat; 40–60% is comfortable'
          : hum > 60
              ? 'Humid air; 40–60% is comfortable'
              : 'Within the comfortable 40–60%',
      level: _level(hum >= 40 && hum <= 60, hum >= 30 && hum <= 70),
    ),
    NightFactor(
      id: 'air',
      title: 'Air quality',
      value: '${tvoc.round()} ppb',
      note: tvoc < 220 ? 'Good air overnight' : 'Airing the room before bed can help',
      level: _level(tvoc < 220, tvoc < 660),
    ),
    if (journal != null) ..._journalFactors(journal),
  ];
  factors.sort((a, b) => a.level.index.compareTo(b.level.index));
  return factors;
}

NightFactor _bedtimeFactor(SleepNight n, int plannedBed) {
  final diff = eveningMinutes(n.bedtime) - plannedBed;
  final off = diff.abs();
  return NightFactor(
    id: 'bedtime',
    title: 'Bedtime vs your plan',
    value: clockFromEvening(eveningMinutes(n.bedtime)),
    note: off <= 15
        ? 'On time for your ${clockFromEvening(plannedBed)} plan'
        : '${hoursMinutes(off)} ${diff > 0 ? 'later' : 'earlier'} than your ${clockFromEvening(plannedBed)} plan',
    level: _level(off <= 30, off <= 60),
  );
}

List<NightFactor> _journalFactors(JournalEntry j) => [
      NightFactor(
        id: 'caffeine',
        title: 'Caffeine',
        value: '${j.caffeineCups} ${j.caffeineCups == 1 ? 'cup' : 'cups'}',
        note: j.caffeineCups >= 3 ? 'More caffeine may lighten sleep for some people' : 'A moderate amount',
        level: _level(j.caffeineCups <= 1, j.caffeineCups <= 2),
        logged: true,
      ),
      NightFactor(
        id: 'stress',
        title: 'Stress',
        value: '${j.stress}/5',
        note: j.stress >= 4 ? 'Stressful days often go with lighter sleep' : 'A calm-to-normal day',
        level: _level(j.stress <= 2, j.stress <= 3),
        logged: true,
      ),
      NightFactor(
        id: 'screens',
        title: 'Screens before bed',
        value: '${j.screenMin} min',
        note: j.screenMin > 30 ? 'Less screen time before bed may help you settle' : 'Little screen time',
        level: _level(j.screenMin <= 30, j.screenMin <= 90),
        logged: true,
      ),
      NightFactor(
        id: 'exercise',
        title: 'Exercise',
        value: '${j.exerciseMin} min',
        note: j.exerciseMin >= 20 ? 'Active days often go with deeper sleep' : 'No real activity logged',
        level: _level(j.exerciseMin >= 20, j.exerciseMin > 0),
        logged: true,
      ),
    ];

// ───────────────────────── Week / month summary ─────────────────────────

class PeriodSummary {
  const PeriodSummary({
    required this.nights,
    required this.avgScore,
    required this.avgAsleepMin,
    required this.avgBed,
    required this.bedSpread,
    required this.avgWake,
    required this.wakeSpread,
    required this.sleepDebtMin,
    required this.goalNights,
    required this.stages,
  });

  factory PeriodSummary.of(List<SleepNight> nights, {required double goalHours}) {
    if (nights.isEmpty) {
      return const PeriodSummary(
        nights: 0, avgScore: 0, avgAsleepMin: 0, avgBed: 0, bedSpread: 0, avgWake: 0, wakeSpread: 0,
        sleepDebtMin: 0, goalNights: 0, stages: {},
      );
    }
    double mean(Iterable<double> v) => v.fold(0.0, (a, b) => a + b) / v.length;
    double sd(List<double> v) {
      final m = mean(v);
      return math.sqrt(mean(v.map((x) => (x - m) * (x - m))));
    }

    final bed = [for (final n in nights) eveningMinutes(n.bedtime).toDouble()];
    final wake = [for (final n in nights) eveningMinutes(n.wakeTime).toDouble()];
    final goal = goalHours * 60;
    final owed = nights.fold(0.0, (a, n) => a + (goal - n.durationMin));
    return PeriodSummary(
      nights: nights.length,
      avgScore: mean(nights.map((n) => n.score.toDouble())),
      avgAsleepMin: mean(nights.map((n) => n.durationMin.toDouble())),
      avgBed: mean(bed),
      bedSpread: sd(bed),
      avgWake: mean(wake),
      wakeSpread: sd(wake),
      sleepDebtMin: math.max(0, owed),
      goalNights: nights.where((n) => n.durationMin >= goal - 15).length,
      stages: stageShare(nights),
    );
  }

  final int nights;
  final double avgScore;
  final double avgAsleepMin;

  /// Average bed and wake times on the evening axis, with their standard
  /// deviation in minutes.
  final double avgBed, bedSpread, avgWake, wakeSpread;

  /// Sleep owed against the goal over the whole period (never negative).
  final double sleepDebtMin;

  /// Nights within 15 minutes of the goal or above it.
  final int goalNights;
  final Map<SleepStage, double> stages;

  String get rhythmLabel => bedSpread <= 30
      ? 'Steady rhythm'
      : bedSpread <= 60
          ? 'Somewhat irregular'
          : 'Irregular';
}
