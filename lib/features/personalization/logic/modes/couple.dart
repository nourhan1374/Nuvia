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

DisturbanceLink partnerDisturbance(List<SleepNight> mine, List<SleepNight> partner, {int nights = 7}) {
  var wakeUps = 0, move = 0, snore = 0, used = 0;
  for (final me in mine.take(nights)) {
    final p = partner.where((x) => dayOnly(x.date) == dayOnly(me.date));
    if (p.isEmpty) continue;
    final other = p.first;
    used++;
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
  }
  return DisturbanceLink(wakeUps: wakeUps, afterMovement: move, afterSnoring: snore, nights: used);
}
