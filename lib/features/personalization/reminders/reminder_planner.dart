import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/common.dart';
import '../logic/mode_insights.dart';
import '../state/mode_programs.dart';

// Works out which phone reminders should exist for the next days. Pure: no
// plugin, no providers (unit tested in test/reminders_test.dart).
// `reminder_sync.dart` turns this list into real local notifications.

enum ReminderKind {
  windDown('Wind-down', 1000000),
  jetLag('Jet-lag step', 2000000),
  preShiftNap('Pre-shift nap', 3000000);

  const ReminderKind(this.label, this.idBase);
  final String label;

  /// Notification ids of this kind are idBase + day number, so each kind and
  /// day has exactly one id: scheduling it again replaces it (no duplicates).
  final int idBase;

  static const idSpan = 1000000;

  /// The kind an id belongs to, or null for ids NUVIA's reminders don't use.
  static ReminderKind? ofId(int id) {
    for (final k in values) {
      if (id >= k.idBase && id < k.idBase + idSpan) return k;
    }
    return null;
  }
}

/// One local notification to schedule.
@immutable
class PlannedReminder {
  const PlannedReminder(
      {required this.id, required this.kind, required this.at, required this.title, required this.body});
  final int id;
  final ReminderKind kind;

  /// Local wall-clock time it should fire.
  final DateTime at;
  final String title;
  final String body;

  /// Stored with the notification. If it differs from what is scheduled, the
  /// reminder is rescheduled. It holds the time, the time-zone offset and
  /// the text, so a schedule or time-zone change is noticed.
  String get fingerprint => '${at.toIso8601String()}|${at.timeZoneOffset.inMinutes}|$title|$body';
}

/// Day number used in ids (days since 1 Jan 2020).
int dayNumber(DateTime d) => dayOnly(d).difference(DateTime(2020)).inDays;

DateTime _at(DateTime day, TimeOfDay t) => DateTime(day.year, day.month, day.day, t.hour, t.minute);

/// Reminders for the next [days] days, in time order, only those still ahead
/// of [now].
///
/// * Wind-down: [windDownLeadMin] before each night's bedtime, when the
///   bedtime reminder is on.
/// * Jet-lag step: two hours before the shifted bedtime of each day of the
///   trip plan, when Travel's "Daily shift reminder" is on.
/// * Pre-shift nap: 15 minutes before the suggested nap before each night
///   shift, when Shift Worker's "Pre-shift nap" is on.
List<PlannedReminder> planReminders({
  required DateTime now,
  required TimeOfDay bedtime,
  required int windDownLeadMin,
  required bool windDownOn,
  required List<JetLagDay> jetLag,
  required bool jetLagOn,
  required List<ShiftEntry> shifts,
  required bool napOn,
  required double shiftGoalHours,
  int days = 7,
}) {
  final today = dayOnly(now);
  final end = today.add(Duration(days: days));
  final out = <PlannedReminder>[];

  if (windDownOn) {
    for (var i = 0; i <= days; i++) {
      final day = today.add(Duration(days: i));
      // A bedtime after midnight belongs to the evening before it.
      final bedDay = bedtime.hour < 12 ? day.add(const Duration(days: 1)) : day;
      final at = _at(bedDay, bedtime).subtract(Duration(minutes: windDownLeadMin));
      out.add(PlannedReminder(
        id: ReminderKind.windDown.idBase + dayNumber(day),
        kind: ReminderKind.windDown,
        at: at,
        title: 'Time to wind down',
        body: 'Bedtime is at ${tod(bedtime)}. Dim the lights and put the screens away.',
      ));
    }
  }

  if (jetLagOn) {
    for (final d in jetLag) {
      if (d.date.isBefore(today) || !d.date.isBefore(end) || d.shiftMin == 0) continue;
      final bedDay = d.bedtime.hour < 12 ? d.date.add(const Duration(days: 1)) : d.date;
      final at = _at(bedDay, d.bedtime).subtract(const Duration(hours: 2));
      final earlier = d.shiftMin < 0;
      out.add(PlannedReminder(
        id: ReminderKind.jetLag.idBase + dayNumber(d.date),
        kind: ReminderKind.jetLag,
        at: at,
        title: 'Jet-lag plan: bed at ${tod(d.bedtime)}',
        body:
            '${d.beforeTrip ? 'Before your trip' : 'Back home'}: ${(d.shiftMin.abs() / 60).toStringAsFixed(d.shiftMin.abs() % 60 == 0 ? 0 : 1)} h '
            '${earlier ? 'earlier' : 'later'} than usual. Up at ${tod(d.wake)}.',
      ));
    }
  }

  if (napOn) {
    for (final s in shifts) {
      if (s.type != ShiftType.night || s.date.isBefore(today) || !s.date.isBefore(end)) continue;
      final w = windowFor(s.date, s.type, shiftGoalHours, preShiftNap: true);
      final nap = w.napStart;
      if (nap == null) continue;
      out.add(PlannedReminder(
        id: ReminderKind.preShiftNap.idBase + dayNumber(s.date),
        kind: ReminderKind.preShiftNap,
        at: _at(s.date, nap).subtract(const Duration(minutes: 15)),
        title: 'Pre-shift nap in 15 minutes',
        body: 'Nap at ${tod(nap)} for up to 30 minutes before tonight\'s night shift.',
      ));
    }
  }

  return [
    for (final r in out)
      if (r.at.isAfter(now)) r
  ]..sort((a, b) => a.at.compareTo(b.at));
}
