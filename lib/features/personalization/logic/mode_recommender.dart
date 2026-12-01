import '../../../core/models/sleep_night.dart';

/// A mode NUVIA thinks may suit the user, with the reason shown in the UI.
class ModeSuggestion {
  const ModeSuggestion(this.modeId, this.reason);
  final String modeId;
  final String reason;
}

/// Suggests a lifestyle mode from simple, explainable signals.
///
/// Only modes the user can safely self-select are suggested — care modes
/// (Baby & Parent, Caretaker, Doctor) always need an explicit choice.
ModeSuggestion? suggestMode({required int age, required List<SleepNight> history}) {
  final recent = history.take(7).toList();
  if (recent.isNotEmpty) {
    final daySleeps = recent.where((n) => n.bedtime.hour >= 6 && n.bedtime.hour < 18).length;
    if (daySleeps * 2 >= recent.length) {
      return const ModeSuggestion('shift', 'Most of your recent sleep started during the day.');
    }
  }
  if (age >= 65) {
    return const ModeSuggestion('elderly', 'Larger text and bed-exit awareness can make nights easier.');
  }
  if (age >= 16 && age <= 25) {
    return const ModeSuggestion('student', 'Protect memory-building sleep around study and exams.');
  }
  return null;
}
