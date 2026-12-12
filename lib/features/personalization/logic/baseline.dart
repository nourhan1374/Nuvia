import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/models/sleep_night.dart';
import '../state/mode_programs.dart';
import 'schedule_math.dart';

// Personal baseline and alert sensitivity, shared by every mode.
//
// Wording rule (SR10, SR17, SR22): values are estimates, links between habits
// and sleep are "possible associations", and nothing here is a diagnosis.

// ───────────────────────── Personal baseline (SR13, SR14) ─────────────────────────

/// Valid nights needed before a baseline is used. The SRS leaves the number
/// to the admin (AR06); this is the app-side default until that setting exists.
const kMinBaselineNights = 7;

/// How many recent nights the baseline looks at.
const kBaselineWindow = 28;

double medianOf(List<double> values) {
  if (values.isEmpty) return 0;
  final s = [...values]..sort();
  final mid = s.length ~/ 2;
  return s.length.isOdd ? s[mid] : (s[mid - 1] + s[mid]) / 2;
}

/// Median and median absolute deviation: the "rolling median and robust
/// deviation" the SRS describes for baselines.
@immutable
class RobustRange {
  const RobustRange(this.median, this.mad);
  factory RobustRange.of(List<double> values) {
    final m = medianOf(values);
    return RobustRange(m, medianOf([for (final v in values) (v - m).abs()]));
  }

  final double median;
  final double mad;

  /// Scaled MAD (≈ standard deviation for normal data), never zero.
  double get spread => math.max(mad * 1.4826, 1e-6);

  /// How many spreads [x] is away from the median.
  double z(double x) => (x - median) / spread;

  double low(double k) => median - k * spread;
  double high(double k) => median + k * spread;
}

@immutable
class PersonalBaseline {
  const PersonalBaseline({
    required this.nights,
    required this.durationMin,
    required this.bedtimeEvening,
    required this.restless,
    required this.respiration,
    required this.restingHr,
    required this.awakeMin,
    required this.bedExits,
    required this.wakeUps,
  });

  /// Valid nights used.
  final int nights;
  final RobustRange durationMin;

  /// Bedtime on the evening-centred axis (see [eveningMinutes]).
  final RobustRange bedtimeEvening;
  final RobustRange restless;
  final RobustRange respiration;
  final RobustRange restingHr;
  final RobustRange awakeMin;
  final RobustRange bedExits;
  final RobustRange wakeUps;

  bool get ready => nights >= kMinBaselineNights;
  int get nightsToGo => math.max(0, kMinBaselineNights - nights);

  static PersonalBaseline compute(List<SleepNight> nights) {
    final n = nights.take(kBaselineWindow).toList();
    RobustRange r(double Function(SleepNight) f) => RobustRange.of([for (final x in n) f(x)]);
    return PersonalBaseline(
      nights: n.length,
      durationMin: r((x) => x.durationMin.toDouble()),
      bedtimeEvening: r((x) => eveningMinutes(x.bedtime.hour * 60 + x.bedtime.minute).toDouble()),
      restless: r((x) => x.restlessMoments.toDouble()),
      respiration: r((x) => x.respAvg),
      restingHr: r((x) => x.hrMin),
      awakeMin: r((x) => x.awakeMin.toDouble()),
      bedExits: r((x) => x.bedExits.toDouble()),
      wakeUps: r((x) => wakeUpsOf(x).toDouble()),
    );
  }
}

/// Wake episodes after falling asleep (the first awake segment is the time
/// taken to fall asleep, not a wake-up).
int wakeUpsOf(SleepNight n) => n.stages.skip(1).where((s) => s.stage == SleepStage.awake).length;

/// The nights a baseline may learn from: nights spent away on a trip are
/// left out (MR18), because the mattress could not record them.
List<SleepNight> baselineNights(List<SleepNight> history,
        {TripPlan? trip, List<TripPlan> pastTrips = const []}) =>
    [
      for (final n in history)
        if ((trip == null || !trip.isAway(n.date)) && !pastTrips.any((t) => t.isAway(n.date))) n
    ];

// ───────────────────────── Alert sensitivity (SR15, SR18) ─────────────────────────

/// How far from the personal baseline a value must be before it is flagged.
/// Each mode sets its own level (SR18: modes change how sensitive alerts are).
enum AlertSensitivity {
  lower('Lower', 3.0),
  balanced('Balanced', 2.5),
  higher('Higher', 2.0);

  const AlertSensitivity(this.label, this.k);
  final String label;

  /// Number of robust spreads from the median.
  final double k;

  static AlertSensitivity forMode(String modeId) => switch (modeId) {
        'elderly' || 'baby' || 'caretaker' => higher,
        'athlete' || 'shift' || 'travel' => lower,
        _ => balanced,
      };

  static String reasonFor(String modeId) => switch (modeId) {
        'elderly' => 'Higher: changes in night-time activity are flagged sooner for you and your caregiver.',
        'baby' => "Higher: your child's wakings and bed exits are reported promptly.",
        'caretaker' => 'Higher: unusual activity of the people you look after is flagged sooner.',
        'athlete' =>
          'Lower: heart rate and restlessness vary more after hard training, so small changes are not flagged.',
        'shift' => 'Lower: changing sleep times are expected on a rota and are not flagged on their own.',
        'travel' => 'Lower: sleep is expected to be unsettled around a trip.',
        _ => 'Balanced: only clear, repeated changes from your baseline are flagged.',
      };
}

/// SR15: flag only repeated or clearly confident deviations, never a single
/// borderline reading. [recent] is newest first.
bool persistentlyHigh(List<double> recent, RobustRange range, AlertSensitivity s, {double minGap = 0}) {
  if (recent.isEmpty) return false;
  bool above(double v, double k) => v > range.high(k) && v - range.median >= minGap;
  final last3 = recent.take(3).toList();
  final repeated = last3.where((v) => above(v, s.k)).length >= 2;
  final confident = above(recent.first, s.k + 1.5);
  return repeated || confident;
}
