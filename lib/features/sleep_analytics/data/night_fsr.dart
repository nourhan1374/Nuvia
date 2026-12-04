import 'dart:math' as math;

import '../../../core/models/sensor_packet.dart';
import '../../../core/models/sleep_night.dart';

List<double> estimateZoneLoads(SleepNight night) {
  if (kFsrZones.isEmpty) return const [];
  final d = night.date;
  final r = math.Random(d.year * 10000 + d.month * 100 + d.day);
  final weights = [
    for (var i = 0; i < kFsrZones.length; i++) 0.7 + r.nextDouble() * 0.6,
  ];
  final total = weights.fold(0.0, (a, b) => a + b);
  return [for (final w in weights) night.avgLoadKg * w / total];
}

/// Average body pressure on each zone over the night (mmHg).
List<double> estimateZonePressures(SleepNight night) => [for (final kg in estimateZoneLoads(night)) loadKgToMmHg(kg)];

/// Average body pressure over the night (mmHg).
double nightBodyPressure(SleepNight night) => totalLoadToMmHg(night.avgLoadKg, zones: kFsrZones.isEmpty ? 4 : kFsrZones.length);

double zoneBalance(List<double> loads) {
  if (loads.length < 2) return 0;
  var left = 0.0, right = 0.0;
  for (var i = 0; i < loads.length; i++) {
    if (i.isEven) {
      left += loads[i];
    } else {
      right += loads[i];
    }
  }
  final total = left + right;
  return total == 0 ? 0 : (right - left) / total;
}
