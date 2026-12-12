import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../../core/models/sleep_night.dart';
import '../../state/mode_programs.dart';

// ───────────────────────── Couple (MR19–MR22) ─────────────────────────

/// MR21: your wake-ups that happened right when your partner moved or snored.
@immutable
class DisturbanceLink {
  const DisturbanceLink(
      {required this.wakeUps, required this.afterMovement, required this.afterSnoring, required this.nights});
  final int wakeUps;
  final int afterMovement;
  final int afterSnoring;
  final int nights;

  int get linked => math.max(afterMovement, afterSnoring);
}

/// One night of [DisturbanceLink], for the per-night table.
@immutable
class NightDisturbance {
  const NightDisturbance(
      {required this.date, required this.wakeUps, required this.afterMovement, required this.afterSnoring});
  final DateTime date;
  final int wakeUps;
  final int afterMovement;
  final int afterSnoring;
}

DisturbanceLink partnerDisturbance(List<SleepNight> mine, List<SleepNight> partner, {int nights = 7}) {
  final list = disturbanceByNight(mine, partner, nights: nights);
  return DisturbanceLink(
    wakeUps: list.fold(0, (a, n) => a + n.wakeUps),
    afterMovement: list.fold(0, (a, n) => a + n.afterMovement),
    afterSnoring: list.fold(0, (a, n) => a + n.afterSnoring),
    nights: list.length,
  );
}

/// Your wake-ups per night and how many came right after the partner moved or
/// snored, newest night first. Nights without the partner's side are skipped.
List<NightDisturbance> disturbanceByNight(List<SleepNight> mine, List<SleepNight> partner, {int nights = 7}) {
  final out = <NightDisturbance>[];
  for (final me in mine.take(nights)) {
    final p = partner.where((x) => dayOnly(x.date) == dayOnly(me.date));
    if (p.isEmpty) continue;
    final other = p.first;
    var wakeUps = 0, move = 0, snore = 0;
    for (final seg in me.stages.skip(1).where((s) => s.stage == SleepStage.awake)) {
      wakeUps++;
      final at = me.bedtime.add(Duration(minutes: seg.startMin.round()));
      final idx = at.difference(other.bedtime).inMinutes ~/ 10;
      bool near(List<double> series, double limit) {
        for (final i in [idx - 1, idx]) {
          if (i >= 0 && i < series.length && series[i] > limit) return true;
        }
        return false;
      }

      if (near(other.movement, 0.45)) move++;
      if (near(other.soundDb, 44)) snore++;
    }
    out.add(NightDisturbance(date: dayOnly(me.date), wakeUps: wakeUps, afterMovement: move, afterSnoring: snore));
  }
  return out;
}
