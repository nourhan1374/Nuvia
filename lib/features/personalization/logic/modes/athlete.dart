import 'package:material_ui/material_ui.dart';

import '../../../../core/models/sleep_night.dart';
import '../../state/mode_programs.dart';
import '../baseline.dart';
import '../weekly.dart';

// ───────────────────────── Athlete (MR08–MR10) ─────────────────────────

@immutable
class RecoveryFactor {
  const RecoveryFactor(this.label, this.value, this.effect);
  final String label;
  final String value;

  /// Points this factor added (+) or took away (−).
  final int effect;
}

/// MR09: a nightly recovery indicator, always labelled as an estimate.
@immutable
class RecoveryEstimate {
  const RecoveryEstimate({required this.available, this.score = 0, this.factors = const [], this.nightsToGo = 0});
  final bool available;
  final int score;
  final List<RecoveryFactor> factors;
  final int nightsToGo;

  String get label => !available
      ? 'Learning'
      : score >= 75
          ? 'Good'
          : score >= 55
              ? 'Moderate'
              : 'Reduced';

  bool get reduced => available && score < 55;
}

RecoveryEstimate recoveryFor(SleepNight night, PersonalBaseline b) {
  if (!b.ready) return RecoveryEstimate(available: false, nightsToGo: b.nightsToGo);
  double c(double z) => z.clamp(-2.0, 2.0).toDouble();
  final dur = (8 * c(b.durationMin.z(night.durationMin.toDouble()))).round();
  final rest = (-6 * c(b.restless.z(night.restlessMoments.toDouble()))).round();
  final resp = (-5 * c(b.respiration.z(night.respAvg))).round();
  final hr = (-8 * c(b.restingHr.z(night.hrMin))).round();
  final score = (70 + dur + rest + resp + hr).clamp(0, 100);
  return RecoveryEstimate(
    available: true,
    score: score,
    factors: [
      RecoveryFactor('Sleep duration', night.durationLabel, dur),
      RecoveryFactor('Restlessness', '${night.restlessMoments} moments', rest),
      RecoveryFactor('Breathing rate', '${night.respAvg.toStringAsFixed(1)} /min', resp),
      RecoveryFactor('Resting heart rate', '${night.hrMin.round()} bpm', hr),
    ],
  );
}

/// MR10: how training load relates to the following night.
@immutable
class TrainingLink {
  const TrainingLink({
    required this.pairs,
    required this.recoveryAfterHard,
    required this.recoveryAfterLight,
    required this.weekLoad,
    required this.usualWeekLoad,
  });

  final int pairs;

  /// Average recovery after high-load days (≥ [hardLoad]) and after light or no training.
  final double? recoveryAfterHard;
  final double? recoveryAfterLight;
  final double weekLoad;
  final double usualWeekLoad;

  static const hardLoad = 90.0;

  /// This week's load is clearly above the previous three weeks' average.
  bool get loadSpike => usualWeekLoad > 0 && weekLoad > usualWeekLoad * 1.3;

  /// This week against a usual week (1 = the same). Null without a usual week.
  double? get loadRatio => usualWeekLoad > 0 ? weekLoad / usualWeekLoad : null;
}

TrainingLink trainingLink({
  required List<SleepNight> history,
  required List<TrainingSession> sessions,
  required PersonalBaseline baseline,
  required DateTime now,
}) {
  final today = dayOnly(now);
  final loadByDay = <DateTime, double>{};
  for (final s in sessions) {
    final d = dayOnly(s.date);
    loadByDay[d] = (loadByDay[d] ?? 0) + s.load;
  }
  final hard = <double>[];
  final light = <double>[];
  for (final n in history.take(28)) {
    final dayBefore = dayOnly(n.date).subtract(const Duration(days: 1));
    final r = recoveryFor(n, baseline);
    if (!r.available) continue;
    final load = loadByDay[dayBefore] ?? 0;
    (load >= TrainingLink.hardLoad ? hard : light).add(r.score.toDouble());
  }
  double sumBetween(int fromDaysAgo, int toDaysAgo) {
    var sum = 0.0;
    loadByDay.forEach((d, l) {
      final ago = today.difference(d).inDays;
      if (ago >= fromDaysAgo && ago < toDaysAgo) sum += l;
    });
    return sum;
  }

  double? avg(List<double> l) => l.isEmpty ? null : l.reduce((a, b) => a + b) / l.length;
  return TrainingLink(
    pairs: hard.length,
    recoveryAfterHard: hard.isEmpty ? null : avg(hard),
    recoveryAfterLight: hard.isEmpty ? null : avg(light),
    weekLoad: sumBetween(0, 7),
    usualWeekLoad: sumBetween(7, 28) / 3,
  );
}

/// Athlete: the recovery estimate for each of the last 7 nights.
List<DayValue> weeklyRecovery(List<SleepNight> history, PersonalBaseline baseline, DateTime now) => [
      for (final d in lastSevenDays(now))
        () {
          final n = nightOn(history, d);
          if (n == null) return DayValue(d, null, note: 'No night recorded');
          final r = recoveryFor(n, baseline);
          return r.available ? DayValue(d, r.score.toDouble()) : DayValue(d, null, note: 'Learning baseline');
        }(),
    ];

// ───────────────────────── Recovery-based training planner ─────────────────────────

/// Training levels the planner works with, lightest first.
enum TrainingLevel {
  rest('Rest / mobility'),
  easy('Easy'),
  moderate('Moderate'),
  hard('Hard');

  const TrainingLevel(this.label);
  final String label;

  static TrainingLevel? byName(String? name) {
    for (final l in values) {
      if (l.name == name) return l;
    }
    return null;
  }

  static TrainingLevel fromIntensity(TrainingIntensity i) => switch (i) {
        TrainingIntensity.easy => easy,
        TrainingIntensity.moderate => moderate,
        TrainingIntensity.hard => hard,
      };
}

/// One day of the plan: the highest level NUVIA suggests and why, plus what
/// the user chose for that day (if anything).
class PlanDay {
  const PlanDay({required this.day, required this.suggested, required this.why, this.chosen});
  final DateTime day;
  final TrainingLevel suggested;
  final String why;
  final TrainingLevel? chosen;

  /// The user planned more than suggested.
  bool get aboveSuggestion => chosen != null && chosen!.index > suggested.index;
}

/// Plans today and the next two days from the latest recovery estimate,
/// recent sessions and this week's load. Suggestions are conservative and
/// general (not medical or coaching advice):
/// * no estimate yet → at most moderate, while the baseline is learned;
/// * reduced recovery (< 55) → rest today, easy tomorrow;
/// * moderate (55–74) → easy or moderate;
/// * good (≥ 75) → hard allowed, unless yesterday was hard or this week's load jumped;
/// * never two hard days in a row.
List<PlanDay> trainingPlan({
  required RecoveryEstimate recovery,
  required TrainingLink link,
  required List<TrainingSession> sessions,
  required Map<String, String> planned,
  required DateTime now,
  int days = 3,
}) {
  final today = dayOnly(now);
  TrainingLevel? loggedOn(DateTime d) {
    TrainingLevel? best;
    for (final s in sessions) {
      if (dayOnly(s.date) == d) {
        final l = TrainingLevel.fromIntensity(s.intensity);
        if (best == null || l.index > best.index) best = l;
      }
    }
    return best;
  }

  final plan = <PlanDay>[];
  TrainingLevel? previous = loggedOn(today.subtract(const Duration(days: 1)));
  for (var i = 0; i < days; i++) {
    final d = today.add(Duration(days: i));
    TrainingLevel level;
    String why;
    if (i == 0) {
      if (!recovery.available) {
        level = TrainingLevel.moderate;
        why =
            'No recovery estimate yet (${recovery.nightsToGo} more nights). Keep sessions moderate while NUVIA learns your baseline.';
      } else if (recovery.score < 55) {
        level = TrainingLevel.rest;
        why =
            'Recovery estimate ${recovery.score} is reduced. A rest or mobility day gives your body time to catch up.';
      } else if (recovery.score < 75) {
        level = TrainingLevel.moderate;
        why =
            'Recovery estimate ${recovery.score} is moderate. A steady session fits; save hard work for a better-recovered day.';
      } else {
        level = TrainingLevel.hard;
        why = 'Recovery estimate ${recovery.score} looks good. A demanding session fits today.';
      }
    } else {
      // Later days: step up gently from the day before, as the estimate can't be known yet.
      final before = plan[i - 1];
      final base = before.chosen ?? before.suggested;
      level = switch (base) {
        TrainingLevel.rest => TrainingLevel.easy,
        TrainingLevel.easy => TrainingLevel.moderate,
        TrainingLevel.moderate =>
          recovery.available && recovery.score >= 75 ? TrainingLevel.hard : TrainingLevel.moderate,
        TrainingLevel.hard => TrainingLevel.easy,
      };
      why = base == TrainingLevel.hard
          ? 'An easier day after a hard one helps recovery.'
          : 'Builds gently on the day before. Check tomorrow\'s recovery estimate before you go hard.';
    }
    if (level == TrainingLevel.hard && previous == TrainingLevel.hard) {
      level = TrainingLevel.easy;
      why = 'The day before is hard, so this day stays easy: two hard days in a row add up fast.';
    }
    if (level == TrainingLevel.hard && link.loadSpike) {
      level = TrainingLevel.moderate;
      why =
          'This week\'s load (${link.weekLoad.round()}) is well above a usual week (${link.usualWeekLoad.round()}), so the plan holds at moderate.';
    }
    final chosen = TrainingLevel.byName(planned[dayKey(d)]);
    plan.add(PlanDay(day: d, suggested: level, why: why, chosen: chosen));
    previous = chosen ?? (i == 0 ? (loggedOn(d) ?? level) : level);
  }
  return plan;
}

// ───────────────────────── Training & recovery chart ─────────────────────────

/// One day of the training-and-recovery chart.
@immutable
class LoadDay {
  const LoadDay({required this.day, required this.load, this.top, this.sessions = 0, this.recoveryNext});
  final DateTime day;

  /// Sum of minutes × intensity for that day (0 = no training).
  final double load;

  /// The hardest session of the day, for the bar colour.
  final TrainingIntensity? top;
  final int sessions;

  /// Recovery estimate of the night after this day (null: not slept yet,
  /// no night recorded, or the baseline is still being learned).
  final double? recoveryNext;
}

/// The last [days] days, oldest first: each day's training load and the
/// recovery estimate of the night that followed it (MR10).
List<LoadDay> loadAndRecovery({
  required List<SleepNight> history,
  required List<TrainingSession> sessions,
  required PersonalBaseline baseline,
  required DateTime now,
  int days = 7,
}) {
  final today = dayOnly(now);
  return [
    for (var i = days - 1; i >= 0; i--)
      () {
        final d = DateTime(today.year, today.month, today.day - i);
        final onDay = [
          for (final s in sessions)
            if (dayOnly(s.date) == d) s
        ];
        TrainingIntensity? top;
        for (final s in onDay) {
          if (top == null || s.intensity.index > top.index) top = s.intensity;
        }
        final night = nightOn(history, DateTime(d.year, d.month, d.day + 1));
        final r = night == null ? null : recoveryFor(night, baseline);
        return LoadDay(
          day: d,
          load: onDay.fold<double>(0, (a, s) => a + s.load),
          top: top,
          sessions: onDay.length,
          recoveryNext: r != null && r.available ? r.score.toDouble() : null,
        );
      }(),
  ];
}
