import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../../core/models/sleep_night.dart';
import '../../state/mode_programs.dart';
import '../baseline.dart';
import '../schedule_math.dart';
import '../weekly.dart';

// ───────────────────────── Travel / Jet lag (MR15–MR18) ─────────────────────────

@immutable
class JetLagDay {
  const JetLagDay(
      {required this.date,
      required this.bedtime,
      required this.wake,
      required this.shiftMin,
      required this.beforeTrip});
  final DateTime date;
  final TimeOfDay bedtime;
  final TimeOfDay wake;

  /// Minutes from the usual schedule (negative = earlier).
  final int shiftMin;
  final bool beforeTrip;

  String get tip {
    if (shiftMin == 0) return 'Back on your usual schedule.';
    final earlier = shiftMin < 0;
    return earlier
        ? 'Get bright light in the morning and dim lights early in the evening.'
        : 'Get light in the late afternoon and avoid bright light early in the morning.';
  }
}

/// Difference wrapped to −12 h…+12 h, so a 23 h difference is "1 h behind".
int wrappedDifference(int minutes) {
  var d = minutes % kMinutesPerDay;
  if (d > 720) d -= kMinutesPerDay;
  if (d < -720) d += kMinutesPerDay;
  return d;
}

/// MR16: shift bedtime and wake time by up to one hour a day — before
/// departure toward the destination, and after return back home.
List<JetLagDay> jetLagPlan(TripPlan trip, TimeOfDay bedtime, TimeOfDay wake, {int maxDaysBefore = 3}) {
  final diff = wrappedDifference(trip.differenceMin);
  if (diff.abs() < 60) return const [];
  final dir = diff > 0 ? -1 : 1; // east → earlier, west → later
  final total = diff.abs();
  final days = <JetLagDay>[];

  final before = math.min(maxDaysBefore, (total / 60).ceil());
  for (var k = 1; k <= before; k++) {
    final int shift = dir * math.min<int>(60 * k, total);
    days.add(JetLagDay(
      date: dayOnly(trip.departure).subtract(Duration(days: before - k + 1)),
      bedtime: shiftTime(bedtime, shift),
      wake: shiftTime(wake, shift),
      shiftMin: shift,
      beforeTrip: true,
    ));
  }

  // After return the body is roughly on destination time (fully, if the trip
  // lasted at least one day per hour of difference).
  final tripDays = math.max(1, dayOnly(trip.returnDate).difference(dayOnly(trip.departure)).inDays);
  final adapted = math.min(total, 60 * tripDays);
  final after = (adapted / 60).ceil();
  for (var j = 0; j <= after; j++) {
    final int shift = dir * math.max<int>(0, adapted - 60 * j);
    days.add(JetLagDay(
      date: dayOnly(trip.returnDate).add(Duration(days: j)),
      bedtime: shiftTime(bedtime, shift),
      wake: shiftTime(wake, shift),
      shiftMin: shift,
      beforeTrip: false,
    ));
  }
  return days;
}

/// MR17: how close sleep is to the personal baseline after the trip.
@immutable
class ReturnProgress {
  const ReturnProgress({required this.started, required this.nightsBack, required this.percent, this.bedtimeOffMin});
  final bool started;
  final int nightsBack;
  final int percent;
  final int? bedtimeOffMin;
}

ReturnProgress returnProgress({
  required TripPlan trip,
  required List<SleepNight> history,
  required PersonalBaseline baseline,
  required DateTime now,
}) {
  final ret = dayOnly(trip.returnDate);
  if (!dayOnly(now).isAfter(ret)) return const ReturnProgress(started: false, nightsBack: 0, percent: 0);
  final back = [
    for (final n in history)
      if (dayOnly(n.date).isAfter(ret)) n
  ];
  if (back.isEmpty || !baseline.ready) {
    return ReturnProgress(started: true, nightsBack: back.length, percent: 0);
  }
  final last = back.first;
  final off = (eveningMinutes(last.bedtime.hour * 60 + last.bedtime.minute) - baseline.bedtimeEvening.median).round();
  final scale = math.max(60, wrappedDifference(trip.differenceMin).abs());
  final bedPart = 1 - math.min(off.abs(), scale) / scale;
  final med = math.max(1.0, baseline.durationMin.median);
  final durPart = 1 - math.min((last.durationMin - med).abs() / med, 1.0);
  return ReturnProgress(
    started: true,
    nightsBack: back.length,
    percent: ((bedPart * 0.6 + durPart * 0.4) * 100).round().clamp(0, 100),
    bedtimeOffMin: off,
  );
}

/// How close one night after a trip is to the personal baseline (0–100), the
/// same measure as [returnProgress].
int adjustmentFor(SleepNight night, TripPlan trip, PersonalBaseline baseline) {
  final off = (eveningMinutes(night.bedtime.hour * 60 + night.bedtime.minute) - baseline.bedtimeEvening.median).round();
  final scale = math.max(60, wrappedDifference(trip.differenceMin).abs());
  final bedPart = 1 - math.min(off.abs(), scale) / scale;
  final med = math.max(1.0, baseline.durationMin.median);
  final durPart = 1 - math.min((night.durationMin - med).abs() / med, 1.0);
  return ((bedPart * 0.6 + durPart * 0.4) * 100).round().clamp(0, 100);
}

/// Travel: adjustment back to the baseline for each of the last 7 days. Days
/// before the return have no value ("Away" while on the trip).
List<DayValue> weeklyAdjustment(List<SleepNight> history, TripPlan? trip, PersonalBaseline baseline, DateTime now) {
  return [
    for (final d in lastSevenDays(now))
      () {
        if (trip == null) return DayValue(d, null, note: 'No trip');
        if (trip.isAway(d)) return DayValue(d, null, note: 'Away');
        if (!d.isAfter(dayOnly(trip.returnDate))) return DayValue(d, null, note: 'Before trip');
        if (!baseline.ready) return DayValue(d, null, note: 'Learning baseline');
        final n = nightOn(history, d);
        if (n == null) return DayValue(d, null, note: 'No night recorded');
        return DayValue(d, adjustmentFor(n, trip, baseline).toDouble());
      }(),
  ];
}

// ───────────────────────── Trip status and small health tips ─────────────────────────

/// Where the user is relative to the trip.
enum TripPhase { upcoming, away, readjusting, done }

/// Days after return during which the user is still "readjusting".
const kReadjustDays = 7;

TripPhase tripPhase(TripPlan trip, DateTime now) {
  final today = dayOnly(now);
  if (today.isBefore(dayOnly(trip.departure))) return TripPhase.upcoming;
  if (!today.isAfter(dayOnly(trip.returnDate))) return TripPhase.away;
  if (today.difference(dayOnly(trip.returnDate)).inDays <= kReadjustDays) return TripPhase.readjusting;
  return TripPhase.done;
}

/// One short line about where the trip stands, e.g. "Leaves in 5 days".
String tripStatus(TripPlan trip, DateTime now) {
  final today = dayOnly(now);
  String days(int n) => '$n day${n == 1 ? '' : 's'}';
  switch (tripPhase(trip, now)) {
    case TripPhase.upcoming:
      final n = dayOnly(trip.departure).difference(today).inDays;
      return n == 1 ? 'Leaves tomorrow' : 'Leaves in ${days(n)}';
    case TripPhase.away:
      final day = today.difference(dayOnly(trip.departure)).inDays + 1;
      final total = trip.nightsAway + 1;
      return day == 1 ? 'Travel day' : 'Away · day $day of $total';
    case TripPhase.readjusting:
      final n = today.difference(dayOnly(trip.returnDate)).inDays;
      return 'Home for ${days(n)} · readjusting';
    case TripPhase.done:
      return 'Trip finished';
  }
}

/// Short, general health tips for each phase (not medical advice). One is
/// shown at a time in the Travel space.
List<String> travelTips(TripPhase? phase) => switch (phase) {
      TripPhase.upcoming => const [
          'Shift your bedtime a little each night before you leave, as the plan shows.',
          'Book a flight that lands in the daytime if you can.',
          'Pack an eye mask and earplugs for sleeping on the way.',
        ],
      TripPhase.away => const [
          'Get daylight at the times your plan suggests. It resets your body clock fastest.',
          'Keep naps under 30 minutes until you have adjusted.',
          'Drink water often. Go easy on alcohol and late caffeine.',
        ],
      TripPhase.readjusting => const [
          'Keep your usual wake time, even after a short night.',
          'Morning light at home helps you readjust.',
          'Avoid long naps until your sleep is back to normal.',
        ],
      TripPhase.done || null => const [
          'Planning a trip? Add it to get a gradual bedtime plan.',
          'A steady sleep routine at home makes jet lag easier to handle.',
        ],
    };
