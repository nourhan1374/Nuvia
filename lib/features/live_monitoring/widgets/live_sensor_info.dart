import 'package:material_ui/material_ui.dart';

import '../../../core/models/sensor_packet.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/sensor_chart.dart';
import '../logic/live_alerts.dart';

/// The sensor tabs as the Live and Home screens show them. Same as the shared
/// [kSensors], except the SGP30 tab is called "Air quality": it measures the
/// air (TVOC, eCO₂), it does not detect asthma.
final List<SensorInfo> liveSensors = [
  for (final s in kSensors)
    s.id == 'sgp' ? SensorInfo(s.id, s.part, 'Air quality', 'TVOC · eCO₂ · asthma triggers', s.bus, s.rate, s.icon, s.color) : s,
];

/// A one-glance status for a sensor tab: "Normal", "Heart rate high", ...
class SensorStatus {
  const SensorStatus(this.label, this.color, this.icon);
  final String label;
  final Color color;
  final IconData icon;

  static const _ok = Icons.check_circle_rounded;
  static const _warn = Icons.warning_amber_rounded;

  /// Status of tab [id] for the newest packet [r], judged against the same
  /// normal ranges the live alerts use, so the tab and the alerts agree.
  static SensorStatus of(String id, SensorPacket r, NormalRanges ranges) {
    switch (id) {
      case 'adxl':
        if (!r.occupied) return const SensorStatus('Out of bed', AppColors.textMid, Icons.bed_outlined);
        if (r.heartRate > ranges.heart.high) return const SensorStatus('Heart rate high', AppColors.coral, _warn);
        if (r.heartRate < ranges.heart.low) return const SensorStatus('Heart rate low', AppColors.coral, _warn);
        if (r.respiration > ranges.breathing.high) return const SensorStatus('Breathing fast', AppColors.amber, _warn);
        if (r.respiration < ranges.breathing.low) return const SensorStatus('Breathing slow', AppColors.amber, _warn);
        return const SensorStatus('Normal', AppColors.mint, _ok);
      case 'fsr':
        return r.occupied
            ? const SensorStatus('In bed', AppColors.mint, Icons.bed_rounded)
            : const SensorStatus('Out of bed', AppColors.amber, Icons.directions_walk_rounded);
      case 'mic':
        return r.snoringNow
            ? const SensorStatus('Snoring now', AppColors.amber, Icons.graphic_eq_rounded)
            : const SensorStatus('Quiet', AppColors.mint, _ok);
      case 'sht':
        if (r.temperature > ranges.temperature.high) return const SensorStatus('Room too warm', AppColors.amber, _warn);
        if (r.temperature < ranges.temperature.low) return const SensorStatus('Room too cold', AppColors.sky, _warn);
        if (!ranges.humidity.contains(r.humidity)) {
          return SensorStatus(r.humidity > ranges.humidity.high ? 'Too humid' : 'Too dry', AppColors.amber, _warn);
        }
        return const SensorStatus('Comfortable', AppColors.mint, _ok);
      default:
        if (r.eco2 > ranges.eco2.high || r.airLabel == 'Poor') {
          return const SensorStatus('Stuffy air', AppColors.coral, _warn);
        }
        if (r.airLabel == 'Moderate') return const SensorStatus('Air: moderate', AppColors.amber, _warn);
        return const SensorStatus('Air: good', AppColors.mint, _ok);
    }
  }
}
