import 'package:material_ui/material_ui.dart';

import '../../../../core/models/sleep_night.dart';
import '../baseline.dart';

// ───────────────────────── Baby / Parent (MR27–MR30) ─────────────────────────

@immutable
class ChildNight {
  const ChildNight({required this.slept, required this.wakings, required this.bedExits, required this.wakeTimes});
  final String slept;
  final int wakings;
  final int bedExits;
  final List<DateTime> wakeTimes;
}

/// MR28: only age-appropriate metrics — duration, night wakings, bed exits.
ChildNight childNightOf(SleepNight n) {
  final wakes = n.stages.skip(1).where((s) => s.stage == SleepStage.awake).toList();
  return ChildNight(
    slept: n.durationLabel,
    wakings: wakes.length,
    bedExits: n.bedExits,
    wakeTimes: [for (final w in wakes) n.bedtime.add(Duration(minutes: w.startMin.round()))],
  );
}

/// MR29: the parent's own wake-ups this week compared with their baseline.
@immutable
class ParentDisruption {
  const ParentDisruption(
      {required this.avgWakeUps, required this.usualWakeUps, required this.awakeMin, required this.ready});
  final double avgWakeUps;
  final double usualWakeUps;
  final int awakeMin;
  final bool ready;

  bool get higherThanUsual => ready && avgWakeUps >= usualWakeUps + 1;
}

ParentDisruption parentDisruption(List<SleepNight> mine, PersonalBaseline b) {
  final week = mine.take(7).toList();
  if (week.isEmpty) return const ParentDisruption(avgWakeUps: 0, usualWakeUps: 0, awakeMin: 0, ready: false);
  final avg = week.fold<int>(0, (a, n) => a + wakeUpsOf(n)) / week.length;
  final awake = (week.fold<int>(0, (a, n) => a + n.awakeMin) / week.length).round();
  return ParentDisruption(avgWakeUps: avg, usualWakeUps: b.wakeUps.median, awakeMin: awake, ready: b.ready);
}
