import '../../state/mode_programs.dart';

// ───────────────────────── Event-based mode suggestion ─────────────────────────

/// A mode that may fit better because of something the user entered.
class EventSuggestion {
  const EventSuggestion({required this.modeId, required this.key, required this.reason});
  final String modeId;

  /// Identifies this one suggestion, so "Not now" hides it for good while a
  /// new event (another exam, another trip) can still be suggested.
  final String key;
  final String reason;
}

/// Looks at exams, the trip and the rota the user entered and suggests the
/// mode made for them. Never suggests the active mode or anything the user
/// dismissed; it only suggests — switching always needs the user's tap.
/// Order: a trip (time-critical) before exams before a rota.
EventSuggestion? eventModeSuggestion({
  required String activeModeId,
  required ModePrograms programs,
  required DateTime now,
}) {
  if (activeModeId == 'doctor') return null;
  final today = dayOnly(now);
  final dismissed = programs.dismissedSuggestions;
  String fmt(DateTime d) => '${d.day}/${d.month}';

  final trip = programs.trip;
  if (activeModeId != 'travel' && trip != null) {
    final toDeparture = dayOnly(trip.departure).difference(today).inDays;
    final sinceReturn = today.difference(dayOnly(trip.returnDate)).inDays;
    final relevant = toDeparture <= 14 && sinceReturn <= 7;
    final key = 'travel:${dayKey(trip.departure)}';
    if (relevant && !dismissed.contains(key)) {
      return EventSuggestion(
        modeId: 'travel',
        key: key,
        reason: toDeparture > 0
            ? 'Your trip to ${trip.destination} starts in $toDeparture day${toDeparture == 1 ? '' : 's'}. '
                'Travel mode shifts your bedtime gradually before you go.'
            : 'You are around your trip to ${trip.destination}. Travel mode tracks how you get back to your usual sleep.',
      );
    }
  }

  if (activeModeId != 'student') {
    final soon = [
      for (final e in programs.exams)
        if (!dayOnly(e.date).isBefore(today) && dayOnly(e.date).difference(today).inDays <= 21) e,
    ]..sort((a, b) => a.date.compareTo(b.date));
    if (soon.isNotEmpty) {
      final e = soon.first;
      final key = 'student:${e.id}';
      if (!dismissed.contains(key)) {
        return EventSuggestion(
          modeId: 'student',
          key: key,
          reason: '${e.title} is on ${fmt(e.date)}. Student mode protects your sleep before exams and deadlines.',
        );
      }
    }
  }

  if (activeModeId != 'shift') {
    final work = [
      for (final s in programs.shifts)
        if (s.type.isWork && !s.date.isBefore(today) && s.date.difference(today).inDays < 7) s,
    ]..sort((a, b) => a.date.compareTo(b.date));
    final kinds = work.map((s) => s.type).toSet();
    final irregular = kinds.contains(ShiftType.night) || kinds.contains(ShiftType.evening) || kinds.length > 1;
    if (work.length >= 2 && irregular) {
      final key = 'shift:${dayKey(work.first.date)}';
      if (!dismissed.contains(key)) {
        return EventSuggestion(
          modeId: 'shift',
          key: key,
          reason: 'You have ${work.length} shifts in the next 7 days, including evening or night work. '
              'Shift Worker mode plans sleep windows around them.',
        );
      }
    }
  }
  return null;
}
