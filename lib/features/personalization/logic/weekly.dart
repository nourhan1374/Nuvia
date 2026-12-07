import '../../../core/models/sleep_night.dart';
import '../state/mode_programs.dart';

// Shared pieces of the 7-day charts (Athlete, Travel, Elderly).

// ───────────────────────── 7-day series ─────────────────────────

/// One day of a weekly chart. [value] is null when there is nothing to show
/// for that day (no night recorded, baseline not ready, before the return…).
class DayValue {
  const DayValue(this.day, this.value, {this.note});
  final DateTime day;
  final double? value;

  /// Why there is no value, or a short label for the day ("Away").
  final String? note;
}

/// The 7 mornings ending today, oldest first.
List<DateTime> lastSevenDays(DateTime now) {
  final today = dayOnly(now);
  return [for (var i = 6; i >= 0; i--) today.subtract(Duration(days: i))];
}

SleepNight? nightOn(List<SleepNight> history, DateTime morning) {
  for (final n in history) {
    if (dayOnly(n.date) == morning) return n;
  }
  return null;
}
