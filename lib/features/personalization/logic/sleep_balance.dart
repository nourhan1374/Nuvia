import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/models/sleep_night.dart';
import 'baseline.dart';
import 'schedule_math.dart';

// ───────────────────────── Weekly sleep balance (every mode) ─────────────────────────

// Came from the former Standard mode, which was removed because it is not one
// of the SRS modes. Sleep debt and the best bedtime help in every mode, so the
// Modes tab now shows them whatever mode is active.

@immutable
class SleepBalance {
  const SleepBalance(
      {required this.debtMin, required this.bestBedtime, required this.bestScore, required this.nights});

  /// Sleep missed against the goal over the last 7 nights (0 if none).
  final int debtMin;

  /// The bedtime half-hour that came with your best average score.
  final TimeOfDay? bestBedtime;
  final int? bestScore;
  final int nights;
}

SleepBalance sleepBalance(List<SleepNight> history, double goalHours) {
  final week = history.take(7).toList();
  final goal = (goalHours * 60).round();
  final debt = week.fold<int>(0, (a, n) => a + math.max(0, goal - n.durationMin));
  final buckets = <int, List<int>>{};
  for (final n in history.take(kBaselineWindow)) {
    final m = n.bedtime.hour * 60 + n.bedtime.minute;
    buckets.putIfAbsent((m ~/ 30) * 30, () => []).add(n.score);
  }
  int? best;
  double bestAvg = -1;
  buckets.forEach((slot, scores) {
    if (scores.length < 3) return;
    final avg = scores.reduce((a, b) => a + b) / scores.length;
    if (avg > bestAvg) {
      bestAvg = avg;
      best = slot;
    }
  });
  return SleepBalance(
    debtMin: debt,
    bestBedtime: best == null ? null : timeFromMinutes(best!),
    bestScore: best == null ? null : bestAvg.round(),
    nights: week.length,
  );
}
