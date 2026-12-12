import 'package:material_ui/material_ui.dart';

import '../../../../core/models/sleep_night.dart';
import '../../state/mode_programs.dart';
import '../baseline.dart';
import '../schedule_math.dart';

// ───────────────────────── Shift worker (MR11–MR14) ─────────────────────────

/// What kind of sleep a session was (MR12: sessions at any time of day).
enum SleepContext {
  night('Night sleep'),
  day('Daytime sleep'),
  nap('Nap');

  const SleepContext(this.label);
  final String label;

  /// How NUVIA classifies a session on its own: under 3 h is a nap, a start
  /// between 06:00 and 18:00 is daytime sleep, anything else night sleep.
  static SleepContext detected(SleepNight n) {
    if (n.durationMin < 180) return nap;
    final h = n.bedtime.hour;
    return h >= 6 && h < 18 ? day : night;
  }

  /// The user's correction for this session if there is one (keyed by
  /// [sleepKey]), otherwise the detected label.
  static SleepContext of(SleepNight n, [Map<String, String> labels = const {}]) =>
      switch (labels[sleepKey(n.bedtime)]) {
        'night' => night,
        'day' => day,
        'nap' => nap,
        _ => detected(n),
      };
}

/// MR13: baselines kept apart by the shift worked before the sleep, so
/// daytime sleep after a night shift is never compared with night sleep.
enum ShiftGroup {
  afterNight('After night shifts'),
  workNight('Work nights (day / evening)'),
  dayOff('Days off'),
  nap('Naps');

  const ShiftGroup(this.label);
  final String label;
}

ShiftType? _shiftOn(List<ShiftEntry> shifts, DateTime day) {
  final d = dayOnly(day);
  for (final s in shifts) {
    if (dayOnly(s.date) == d) return s.type;
  }
  return null;
}

ShiftGroup shiftGroupOf(SleepNight n, List<ShiftEntry> shifts, {Map<String, String> labels = const {}}) {
  final ctx = SleepContext.of(n, labels);
  if (ctx == SleepContext.nap) return ShiftGroup.nap;
  final startDay = dayOnly(n.bedtime);
  if (ctx == SleepContext.day) return ShiftGroup.afterNight;
  // Night sleep: a night shift that started the evening before also counts as
  // "after night" when sleep began in the early morning.
  final next = _shiftOn(shifts, startDay.add(const Duration(days: 1)));
  final same = _shiftOn(shifts, startDay);
  if (same == ShiftType.night && n.bedtime.hour < 12) return ShiftGroup.afterNight;
  if ((same != null && same.isWork) || (next != null && next.isWork)) return ShiftGroup.workNight;
  return ShiftGroup.dayOff;
}

@immutable
class GroupBaseline {
  const GroupBaseline(this.group, this.nights, this.durationMin, this.efficiency);
  final ShiftGroup group;
  final int nights;
  final RobustRange durationMin;
  final double efficiency;
}

/// MR14: a recommended sleep window before or after an upcoming shift.
@immutable
class ShiftWindow {
  const ShiftWindow({
    required this.date,
    required this.shift,
    required this.sleepStart,
    required this.sleepEnd,
    required this.note,
    this.napStart,
  });
  final DateTime date;
  final ShiftType shift;
  final TimeOfDay sleepStart;
  final TimeOfDay sleepEnd;
  final String note;
  final TimeOfDay? napStart;
}

@immutable
class ShiftInsight {
  const ShiftInsight({
    required this.pattern,
    required this.baselines,
    required this.lastGroup,
    required this.lastVsOwnBaselineMin,
    required this.windows,
    required this.daySessions,
    required this.naps,
  });

  /// "Rotating", "Fixed night", … or "Not set" (MR11).
  final String pattern;
  final List<GroupBaseline> baselines;
  final ShiftGroup? lastGroup;

  /// Last session's sleep compared with the median of its own group.
  final int? lastVsOwnBaselineMin;
  final List<ShiftWindow> windows;
  final int daySessions;
  final int naps;
}

String shiftPattern(List<ShiftEntry> shifts, DateTime now) {
  final today = dayOnly(now);
  final soon = {
    for (final s in shifts)
      if (!s.date.isBefore(today) && s.date.isBefore(today.add(const Duration(days: 14))) && s.type.isWork) s.type,
  };
  if (soon.isEmpty) return 'Not set';
  if (soon.length > 1) return 'Rotating';
  return 'Fixed ${soon.first.label.toLowerCase()}';
}

ShiftWindow windowFor(DateTime date, ShiftType shift, double goalHours, {bool preShiftNap = true}) {
  final goal = (goalHours * 60).round();
  switch (shift) {
    case ShiftType.night:
      // Sleep soon after getting home, in the dark; optional nap before.
      return ShiftWindow(
        date: date,
        shift: shift,
        sleepStart: const TimeOfDay(hour: 8, minute: 0),
        sleepEnd: shiftTime(const TimeOfDay(hour: 8, minute: 0), goal),
        napStart: preShiftNap ? const TimeOfDay(hour: 20, minute: 30) : null,
        note: 'Day sleep after your night shift. Blackout the room and silence your phone.',
      );
    case ShiftType.evening:
      return ShiftWindow(
        date: date,
        shift: shift,
        sleepStart: const TimeOfDay(hour: 0, minute: 0),
        sleepEnd: shiftTime(const TimeOfDay(hour: 0, minute: 0), goal),
        note: 'Wind down for an hour after the evening shift before bed.',
      );
    case ShiftType.day:
      const wake = TimeOfDay(hour: 5, minute: 45);
      return ShiftWindow(
        date: date,
        shift: shift,
        sleepStart: suggestedBedtime(wake, goalHours),
        sleepEnd: wake,
        note: 'Early start: be in bed early the night before.',
      );
    case ShiftType.off:
      return ShiftWindow(
        date: date,
        shift: shift,
        sleepStart: const TimeOfDay(hour: 23, minute: 0),
        sleepEnd: shiftTime(const TimeOfDay(hour: 23, minute: 0), goal),
        note: 'Day off: keep part of your usual sleep so the next shift is easier.',
      );
  }
}

ShiftInsight shiftInsight({
  required List<SleepNight> history,
  required List<ShiftEntry> shifts,
  required double goalHours,
  required DateTime now,
  bool preShiftNap = true,
  Map<String, String> labels = const {},
}) {
  final recent = history.take(kBaselineWindow).toList();
  final grouped = <ShiftGroup, List<SleepNight>>{};
  for (final n in recent) {
    grouped.putIfAbsent(shiftGroupOf(n, shifts, labels: labels), () => []).add(n);
  }
  final baselines = [
    for (final g in ShiftGroup.values)
      if (grouped[g] case final list? when list.isNotEmpty)
        GroupBaseline(
          g,
          list.length,
          RobustRange.of([for (final n in list) n.durationMin.toDouble()]),
          medianOf([for (final n in list) n.efficiency]),
        ),
  ];
  ShiftGroup? lastGroup;
  int? lastVs;
  if (recent.isNotEmpty) {
    lastGroup = shiftGroupOf(recent.first, shifts, labels: labels);
    final own = baselines.where((b) => b.group == lastGroup);
    if (own.isNotEmpty && own.first.nights >= 3) {
      lastVs = (recent.first.durationMin - own.first.durationMin.median).round();
    }
  }
  final today = dayOnly(now);
  final windows = [
    for (final s in [...shifts]..sort((a, b) => a.date.compareTo(b.date)))
      if (!s.date.isBefore(today) && s.type.isWork) windowFor(s.date, s.type, goalHours, preShiftNap: preShiftNap),
  ].take(3).toList();

  return ShiftInsight(
    pattern: shiftPattern(shifts, now),
    baselines: baselines,
    lastGroup: lastGroup,
    lastVsOwnBaselineMin: lastVs,
    windows: windows,
    daySessions: recent.where((n) => SleepContext.of(n, labels) == SleepContext.day).length,
    naps: recent.where((n) => SleepContext.of(n, labels) == SleepContext.nap).length,
  );
}

// ───────────────────────── Rota summary and day timeline ─────────────────────────

/// How many days of each kind are set in [days] days from [from] (unset days
/// are not counted).
Map<ShiftType, int> rotaCounts(List<ShiftEntry> shifts, DateTime from, int days) {
  final start = dayOnly(from);
  final end = start.add(Duration(days: days));
  final counts = <ShiftType, int>{};
  for (final s in shifts) {
    final d = dayOnly(s.date);
    if (!d.isBefore(start) && d.isBefore(end)) counts[s.type] = (counts[s.type] ?? 0) + 1;
  }
  return counts;
}

/// The part of a 24-hour line covered from [from] to [to], as fractions of
/// the day (0 = 00:00, 1 = 24:00). A span past midnight comes back as two
/// pieces, so it can be drawn on one day's line.
List<(double, double)> daySpans(TimeOfDay from, TimeOfDay to) {
  final a = (from.hour * 60 + from.minute) / kMinutesPerDay;
  final b = (to.hour * 60 + to.minute) / kMinutesPerDay;
  if (a == b) return const [];
  return a < b ? [(a, b)] : [(a, 1.0), if (b > 0) (0.0, b)];
}
