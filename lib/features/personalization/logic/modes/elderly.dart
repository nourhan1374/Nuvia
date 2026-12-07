import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../../core/models/sleep_night.dart';
import '../../state/mode_programs.dart';
import '../baseline.dart';
import '../schedule_math.dart';
import '../weekly.dart';

// ───────────────────────── Elderly (MR23–MR26) ─────────────────────────

/// One time out of bed during the night (MR23).
@immutable
class BedExit {
  const BedExit(this.leftAt, this.minutes);
  final DateTime leftAt;
  final int minutes;
  DateTime get backAt => leftAt.add(Duration(minutes: minutes));
}

/// Bed exits estimated from FSR occupancy: the longest wake periods of the
/// night, one per recorded exit.
List<BedExit> bedExitsOf(SleepNight n) {
  final wakes = [...n.stages.skip(1).where((s) => s.stage == SleepStage.awake)]
    ..sort((a, b) => b.durationMin.compareTo(a.durationMin));
  final exits = [
    for (final s in wakes.take(n.bedExits))
      BedExit(n.bedtime.add(Duration(minutes: s.startMin.round())), math.max(2, (s.durationMin * 2.2).round())),
  ]..sort((a, b) => a.leftAt.compareTo(b.leftAt));
  return exits;
}

/// True when [t] lies in the window [from, until), which may cross midnight.
bool inWindow(TimeOfDay t, TimeOfDay from, TimeOfDay until) {
  final m = minutesOf(t), a = minutesOf(from), b = minutesOf(until);
  if (a == b) return true; // whole day
  return a < b ? m >= a && m < b : m >= a || m < b;
}

@immutable
class ActivityFlag {
  const ActivityFlag(this.title, this.evidence);
  final String title;
  final String evidence;
}

@immutable
class ElderlyInsight {
  const ElderlyInsight(
      {required this.lastNight, required this.longExits, required this.flags, required this.baselineReady});

  final List<BedExit> lastNight;

  /// MR24: exits longer than the limit and inside the notification window.
  final List<BedExit> longExits;

  /// MR25: activity that differs from the personal baseline.
  final List<ActivityFlag> flags;
  final bool baselineReady;
}

ElderlyInsight elderlyInsight({
  required List<SleepNight> history,
  required PersonalBaseline baseline,
  required ElderlyPlan plan,
  AlertSensitivity sensitivity = AlertSensitivity.higher,
}) {
  if (history.isEmpty) {
    return ElderlyInsight(lastNight: const [], longExits: const [], flags: const [], baselineReady: baseline.ready);
  }
  final exits = bedExitsOf(history.first);
  final long = [
    for (final e in exits)
      if (e.minutes > plan.noReturnMin && inWindow(TimeOfDay.fromDateTime(e.leftAt), plan.notifyFrom, plan.notifyUntil))
        e,
  ];
  final flags = <ActivityFlag>[];
  if (baseline.ready) {
    final recent = history.take(3).toList();
    final ex = [for (final n in recent) n.bedExits.toDouble()];
    if (persistentlyHigh(ex, baseline.bedExits, sensitivity, minGap: 1)) {
      flags.add(ActivityFlag(
        'More bed exits than usual',
        'Last nights: ${ex.map((e) => e.round()).join(', ')} · usual about ${baseline.bedExits.median.round()}',
      ));
    }
    final rs = [for (final n in recent) n.restlessMoments.toDouble()];
    if (persistentlyHigh(rs, baseline.restless, sensitivity, minGap: 2)) {
      flags.add(ActivityFlag(
        'More restless than usual',
        'Last nights: ${rs.map((e) => e.round()).join(', ')} moments · usual about ${baseline.restless.median.round()}',
      ));
    }
  }
  return ElderlyInsight(lastNight: exits, longExits: long, flags: flags, baselineReady: baseline.ready);
}

/// Elderly: bed exits for each of the last 7 nights.
List<DayValue> weeklyBedExits(List<SleepNight> history, DateTime now) => [
      for (final d in lastSevenDays(now))
        () {
          final n = nightOn(history, d);
          return n == null ? DayValue(d, null, note: 'No night recorded') : DayValue(d, n.bedExits.toDouble());
        }(),
    ];
