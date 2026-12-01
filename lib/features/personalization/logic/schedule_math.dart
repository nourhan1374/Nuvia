import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/models/sleep_night.dart';

/// Pure scheduling helpers used by the Personalization module.
///
/// Everything here is free of widgets and providers so it can be unit tested
/// (see `test/personalization_test.dart`).

const int kMinutesPerDay = 24 * 60;

/// Minutes since midnight.
int minutesOf(TimeOfDay t) => t.hour * 60 + t.minute;

/// Builds a [TimeOfDay] from any minute count (wraps around midnight).
TimeOfDay timeFromMinutes(int minutes) {
  final m = ((minutes % kMinutesPerDay) + kMinutesPerDay) % kMinutesPerDay;
  return TimeOfDay(hour: m ~/ 60, minute: m % 60);
}

/// [t] moved by [minutes] (negative = earlier), wrapping around midnight.
TimeOfDay shiftTime(TimeOfDay t, int minutes) => timeFromMinutes(minutesOf(t) + minutes);

/// Hours between [bedtime] and [wake], crossing midnight when needed.
/// Equal times count as a full 24 h window.
double hoursInWindow(TimeOfDay bedtime, TimeOfDay wake) {
  final b = minutesOf(bedtime);
  var w = minutesOf(wake);
  if (w <= b) w += kMinutesPerDay;
  return (w - b) / 60;
}

/// The bedtime that gives [goalHours] of sleep before [wake], allowing
/// [latencyMin] minutes to fall asleep. Rounded to the nearest 5 minutes.
TimeOfDay suggestedBedtime(TimeOfDay wake, double goalHours, {int latencyMin = 15}) {
  final raw = minutesOf(wake) - (goalHours * 60).round() - latencyMin;
  final rounded = (raw / 5).round() * 5;
  return timeFromMinutes(rounded);
}

/// Bedtime expressed on an evening-centred axis (12:00 → 0 … 11:59 next day → 1439)
/// so that 23:30 and 00:30 are one hour apart instead of 23.
int eveningMinutes(int minutesSinceMidnight) {
  final m = minutesSinceMidnight % kMinutesPerDay;
  return m < 12 * 60 ? m + 12 * 60 : m - 12 * 60;
}

/// Signed difference [actual] − [target] in minutes, in the range −720…720.
/// Positive means later than planned.
int signedDeviation(int actualMinutes, int targetMinutes) =>
    eveningMinutes(actualMinutes) - eveningMinutes(targetMinutes);

/// How closely recent nights followed the plan.
class ScheduleInsight {
  const ScheduleInsight({
    required this.nights,
    required this.deviationsMin,
    required this.averageBedtime,
    required this.averageDeviationMin,
    required this.onScheduleNights,
    required this.goalMetNights,
    required this.averageSleepHours,
    required this.consistency,
  });

  /// Number of nights analysed.
  final int nights;

  /// Bedtime − planned bedtime for each night, oldest first (minutes).
  final List<int> deviationsMin;

  final TimeOfDay averageBedtime;

  /// Positive = usually later than planned.
  final int averageDeviationMin;

  /// Nights within [ScheduleInsights.toleranceMin] of the planned bedtime.
  final int onScheduleNights;

  /// Nights whose actual sleep reached the goal.
  final int goalMetNights;

  final double averageSleepHours;

  /// 0–100: how regular bedtimes are (100 = same minute every night).
  final int consistency;

  bool get isEmpty => nights == 0;

  static const empty = ScheduleInsight(
    nights: 0,
    deviationsMin: [],
    averageBedtime: TimeOfDay(hour: 23, minute: 0),
    averageDeviationMin: 0,
    onScheduleNights: 0,
    goalMetNights: 0,
    averageSleepHours: 0,
    consistency: 0,
  );
}

class ScheduleInsights {
  ScheduleInsights._();

  /// A bedtime within this many minutes of the plan counts as "on schedule".
  static const toleranceMin = 30;

  /// Compares the most recent [days] nights (index 0 = last night) with the plan.
  static ScheduleInsight compute({
    required List<SleepNight> history,
    required TimeOfDay plannedBedtime,
    required double goalHours,
    int days = 7,
  }) {
    final recent = history.take(days).toList().reversed.toList(); // oldest first
    if (recent.isEmpty) return ScheduleInsight.empty;

    final target = minutesOf(plannedBedtime);
    final deviations = [
      for (final n in recent) signedDeviation(n.bedtime.hour * 60 + n.bedtime.minute, target),
    ];
    final evening = [for (final n in recent) eveningMinutes(n.bedtime.hour * 60 + n.bedtime.minute)];

    final meanEvening = evening.reduce((a, b) => a + b) / evening.length;
    final variance = evening.map((e) => math.pow(e - meanEvening, 2)).reduce((a, b) => a + b) / evening.length;
    final sd = math.sqrt(variance);

    final avgDev = deviations.reduce((a, b) => a + b) / deviations.length;
    final goalMin = goalHours * 60;

    return ScheduleInsight(
      nights: recent.length,
      deviationsMin: deviations,
      averageBedtime: timeFromMinutes(meanEvening.round() + 12 * 60),
      averageDeviationMin: avgDev.round(),
      onScheduleNights: deviations.where((d) => d.abs() <= toleranceMin).length,
      goalMetNights: recent.where((n) => n.durationMin >= goalMin - 5).length,
      averageSleepHours: recent.map((n) => n.durationMin).reduce((a, b) => a + b) / recent.length / 60,
      // A 60-minute spread in bedtimes costs 50 points.
      consistency: (100 - sd * 50 / 60).clamp(0, 100).round(),
    );
  }

  /// One short, friendly suggestion based on [i].
  static String tip(ScheduleInsight i, {required TimeOfDay windDownStart}) {
    if (i.isEmpty) return 'Sleep on NUVIA for a few nights to see how you keep to your plan.';
    final dev = i.averageDeviationMin;
    if (dev > toleranceMin) {
      return 'You usually get to bed about ${_human(dev)} later than planned. '
          'Start winding down at ${_fmt(windDownStart)} to make it easier.';
    }
    if (dev < -toleranceMin) {
      return 'You often go to bed ${_human(-dev)} early. If you lie awake, try a slightly later bedtime.';
    }
    if (i.consistency < 60) {
      return 'Your average is on plan, but bedtimes vary a lot. Regular nights make falling asleep easier.';
    }
    return 'Nicely done — you are keeping to your plan. Keep the same wake time on weekends too.';
  }

  static String _human(int minutes) {
    if (minutes < 60) return '$minutes min';
    final h = minutes ~/ 60;
    final m = minutes % 60;
    return m == 0 ? '${h}h' : '${h}h ${m}m';
  }

  static String _fmt(TimeOfDay t) => '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
}
