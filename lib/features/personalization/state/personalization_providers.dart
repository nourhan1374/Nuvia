import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/providers.dart';
import '../../../core/models/sleep_mode.dart';
import '../../user_management/auth_service.dart';
import '../logic/mode_recommender.dart';
import '../logic/schedule_math.dart';
import 'mode_programs.dart';
import 'personalization_models.dart';

// Module 4 · Personalization state.
//
// Shared app-wide values (active mode, goal, schedule, alarm, bedtime reminder)
// stay in `core/api/providers.dart` because Home, Profile and Register read
// them too. Everything only this module needs lives here.

// ───────────────────────── Per-mode preferences ─────────────────────────

final modePreferencesProvider =
    NotifierProvider<ModePreferencesNotifier, Map<String, ModePreferences>>(ModePreferencesNotifier.new);

class ModePreferencesNotifier extends Notifier<Map<String, ModePreferences>> {
  @override
  Map<String, ModePreferences> build() => const {};

  ModePreferences of(SleepMode mode) => state[mode.id] ?? ModePreferences.defaultsFor(mode);

  void save(String modeId, ModePreferences prefs) => state = {...state, modeId: prefs};

  /// Replaces everything (used when another account signs in).
  void replaceAll(Map<String, ModePreferences> all) => state = Map.unmodifiable(all);
}

/// Looks a mode up by id, falling back to the first mode in the list.
SleepMode modeById(List<SleepMode> modes, String id) =>
    modes.firstWhere((m) => m.id == id, orElse: () => modes.first);

// ───────────────────────── Nightly routine ─────────────────────────

final sleepRoutineProvider = NotifierProvider<SleepRoutineNotifier, SleepRoutine>(SleepRoutineNotifier.new);

class SleepRoutineNotifier extends Notifier<SleepRoutine> {
  @override
  SleepRoutine build() => const SleepRoutine();

  void apply(SleepRoutine Function(SleepRoutine current) change) => state = change(state);

  void replace(SleepRoutine routine) => state = routine;
}

/// When the wind-down reminder fires tonight.
final windDownStartProvider = Provider<TimeOfDay>((ref) {
  final schedule = ref.watch(scheduleProvider);
  final routine = ref.watch(sleepRoutineProvider);
  return shiftTime(schedule.bedtime, -routine.windDownLeadMin);
});

/// When the smart-wake window opens (alarm time minus the window).
final smartWakeStartProvider = Provider<TimeOfDay>((ref) {
  final schedule = ref.watch(scheduleProvider);
  final routine = ref.watch(sleepRoutineProvider);
  return shiftTime(schedule.wake, -routine.smartWakeWindowMin);
});

// ───────────────────────── Insights & suggestions ─────────────────────────

/// Last 7 nights compared with the planned bedtime and the active goal.
final scheduleInsightProvider = Provider<ScheduleInsight>((ref) {
  return ScheduleInsights.compute(
    history: ref.watch(historyProvider),
    plannedBedtime: ref.watch(scheduleProvider).bedtime,
    goalHours: ref.watch(sleepGoalProvider),
  );
});

/// A suggested mode (with its reason) when it differs from the active one.
final modeSuggestionProvider = Provider<(SleepMode, String)?>((ref) {
  final suggestion = suggestMode(age: ref.watch(userProvider).age, history: ref.watch(historyProvider));
  if (suggestion == null || suggestion.modeId == ref.watch(activeModeIdProvider)) return null;
  for (final m in ref.watch(modesProvider)) {
    if (m.id == suggestion.modeId) return (m, suggestion.reason);
  }
  return null;
});

/// The suggestion the user closed with "Not now" (so it stays hidden).
final dismissedSuggestionProvider = StateProvider<String?>((ref) => null);

// ───────────────────────── Care contacts ─────────────────────────

/// People linked to each care mode, keyed by mode id.
final careContactsProvider =
    NotifierProvider<CareContactsNotifier, Map<String, List<CareContact>>>(CareContactsNotifier.new);

class CareContactsNotifier extends Notifier<Map<String, List<CareContact>>> {
  @override
  // Every account starts with nobody linked; people are added by invite.
  Map<String, List<CareContact>> build() => const {};

  List<CareContact> of(String modeId) => state[modeId] ?? const [];

  /// Adds a pending invite. Sharing starts only after the person accepts.
  CareContact invite(
    String modeId, {
    required String name,
    required String relation,
    required CareAccess access,
    Set<CareNotice>? notices,
  }) {
    final contact = CareContact(
      id: '${modeId}_${DateTime.now().microsecondsSinceEpoch}',
      name: name.trim(),
      relation: relation.trim(),
      access: CareAccess.clampFor(modeId, access),
      notices: notices ?? CareNotice.defaultsFor(modeId),
    );
    state = {...state, modeId: [...of(modeId), contact]};
    return contact;
  }

  /// Caregivers can never be given full physiological data (CR03), so the
  /// level is limited to what [modeId] allows.
  void setAccess(String modeId, String contactId, CareAccess access) => state = {
        ...state,
        modeId: [for (final c in of(modeId)) c.id == contactId ? c.copyWith(access: CareAccess.clampFor(modeId, access)) : c],
      };

  /// Turns one notification on or off for a linked person (UR10).
  void toggleNotice(String modeId, String contactId, CareNotice notice) => state = {
        ...state,
        modeId: [
          for (final c in of(modeId))
            if (c.id != contactId)
              c
            else
              c.copyWith(notices: c.notices.contains(notice) ? ({...c.notices}..remove(notice)) : {...c.notices, notice}),
        ],
      };

  /// Demo only: stands in for the invited person accepting in their own app.
  /// Clearly labelled in the UI until the backend sends real invites.
  void simulateAccept(String modeId, String contactId) => state = {
        ...state,
        modeId: [for (final c in of(modeId)) c.id == contactId ? c.copyWith(consented: true) : c],
      };

  void replaceAll(Map<String, List<CareContact>> all) => state = Map.unmodifiable(all);

  void remove(String modeId, String contactId) => state = {
        ...state,
        modeId: [for (final c in of(modeId)) if (c.id != contactId) c],
      };
}

// ───────────────────────── Mode programs ─────────────────────────

/// Exam dates, training log, shifts, trip, partner, bed-exit limits and the
/// child's bed setup: what the user entered inside each mode's space.
final modeProgramsProvider = NotifierProvider<ModeProgramsNotifier, ModePrograms>(ModeProgramsNotifier.new);

class ModeProgramsNotifier extends Notifier<ModePrograms> {
  @override
  ModePrograms build() => const ModePrograms();

  void replace(ModePrograms programs) => state = programs;

  int _seq = 0;

  /// Unique even when several entries are added in the same microsecond.
  String _id() => '${DateTime.now().microsecondsSinceEpoch}-${_seq++}';

  // Student
  void addExam(String title, DateTime date, {bool deadline = false}) {
    final list = [
      ...state.exams,
      ExamEntry(id: _id(), title: title.trim().isEmpty ? (deadline ? 'Deadline' : 'Exam') : title.trim(), date: dayOnly(date), isDeadline: deadline),
    ]..sort((a, b) => a.date.compareTo(b.date));
    state = state.copyWith(exams: list);
  }

  void removeExam(String id) => state = state.copyWith(exams: [for (final e in state.exams) if (e.id != id) e]);

  /// Changes an exam's subject, date or type; the list stays in date order.
  void updateExam(String id, {required String title, required DateTime date, required bool deadline}) {
    final list = [
      for (final e in state.exams)
        if (e.id == id)
          e.copyWith(
              title: title.trim().isEmpty ? (deadline ? 'Deadline' : 'Exam') : title.trim(),
              date: dayOnly(date),
              isDeadline: deadline)
        else
          e
    ]..sort((a, b) => a.date.compareTo(b.date));
    state = state.copyWith(exams: list);
  }

  /// Sets a day's caffeine and water. A day set to 0 and 0 is removed.
  void setIntake(DateTime day, {required int caffeineCups, required int waterGlasses}) {
    final d = dayOnly(day);
    final entry = IntakeDay(date: d).copyWith(caffeineCups: caffeineCups, waterGlasses: waterGlasses);
    final list = [
      for (final e in state.intake)
        if (dayOnly(e.date) != d) e,
      if (!entry.isEmpty) entry,
    ]..sort((a, b) => b.date.compareTo(a.date));
    state = state.copyWith(intake: list);
  }

  /// Adds (or with a negative number removes) cups or glasses for a day.
  void adjustIntake(DateTime day, {int caffeine = 0, int water = 0}) {
    final current = intakeOn(day) ?? IntakeDay(date: dayOnly(day));
    setIntake(day,
        caffeineCups: current.caffeineCups + caffeine, waterGlasses: current.waterGlasses + water);
  }

  void clearIntake(DateTime day) => setIntake(day, caffeineCups: 0, waterGlasses: 0);

  IntakeDay? intakeOn(DateTime day) {
    final d = dayOnly(day);
    for (final e in state.intake) {
      if (dayOnly(e.date) == d) return e;
    }
    return null;
  }

  // Athlete
  void logTraining({required DateTime date, required String type, required int minutes, required TrainingIntensity intensity}) {
    final list = [
      TrainingSession(id: _id(), date: dayOnly(date), type: type, durationMin: minutes, intensity: intensity),
      ...state.training,
    ]..sort((a, b) => b.date.compareTo(a.date));
    state = state.copyWith(training: list);
  }

  void removeTraining(String id) =>
      state = state.copyWith(training: [for (final t in state.training) if (t.id != id) t]);

  /// Puts a removed session back (Undo), keeping its id.
  void restoreTraining(TrainingSession s) => state = state.copyWith(
      training: [s, for (final t in state.training) if (t.id != s.id) t]..sort((a, b) => b.date.compareTo(a.date)));

  /// Changes a logged session; the log stays newest first.
  void updateTraining(String id,
      {required DateTime date, required String type, required int minutes, required TrainingIntensity intensity}) {
    final list = [
      for (final t in state.training)
        if (t.id == id)
          t.copyWith(date: dayOnly(date), type: type, durationMin: minutes, intensity: intensity)
        else
          t
    ]..sort((a, b) => b.date.compareTo(a.date));
    state = state.copyWith(training: list);
  }

  /// DEMO ONLY: two weeks of typical sessions, marked as samples, so the
  /// Athlete charts can be tried before real training is logged.
  void addSampleWeeks(DateTime now) {
    const pattern = <(int, String, int, TrainingIntensity)>[
      (1, 'Running', 45, TrainingIntensity.moderate),
      (2, 'Gym', 60, TrainingIntensity.hard),
      (4, 'Cycling', 90, TrainingIntensity.easy),
      (5, 'Football', 75, TrainingIntensity.hard),
      (6, 'Running', 30, TrainingIntensity.easy),
      (8, 'Gym', 60, TrainingIntensity.moderate),
      (9, 'Swimming', 45, TrainingIntensity.moderate),
      (11, 'Running', 60, TrainingIntensity.hard),
      (12, 'Gym', 45, TrainingIntensity.moderate),
    ];
    final today = dayOnly(now);
    final samples = [
      for (final (ago, type, min, i) in pattern)
        TrainingSession(
            id: 'sample-${_id()}',
            date: today.subtract(Duration(days: ago)),
            type: type,
            durationMin: min,
            intensity: i,
            demo: true),
    ];
    state = state.copyWith(
        training: [for (final t in state.training) if (!t.demo) t, ...samples]..sort((a, b) => b.date.compareTo(a.date)));
  }

  void removeSamples() => state = state.copyWith(training: [for (final t in state.training) if (!t.demo) t]);

  // Shift worker
  void setShift(DateTime date, ShiftType type) {
    final d = dayOnly(date);
    final list = [for (final s in state.shifts) if (dayOnly(s.date) != d) s, ShiftEntry(d, type)]
      ..sort((a, b) => a.date.compareTo(b.date));
    state = state.copyWith(shifts: list);
  }

  void clearShift(DateTime date) {
    final d = dayOnly(date);
    state = state.copyWith(shifts: [for (final s in state.shifts) if (dayOnly(s.date) != d) s]);
  }

  /// Fills the next [days] days from a repeating pattern (e.g. a rota).
  void applyPattern(DateTime from, List<ShiftType> pattern, {int days = 14}) {
    if (pattern.isEmpty) return;
    final start = dayOnly(from);
    final end = start.add(Duration(days: days));
    final kept = [for (final s in state.shifts) if (s.date.isBefore(start) || !s.date.isBefore(end)) s];
    final list = [
      ...kept,
      for (var i = 0; i < days; i++) ShiftEntry(start.add(Duration(days: i)), pattern[i % pattern.length]),
    ]..sort((a, b) => a.date.compareTo(b.date));
    state = state.copyWith(shifts: list);
  }

  // Travel
  void setTrip(TripPlan trip) => state = state.copyWith(trip: trip);
  void clearTrip() => state = state.copyWith(clearTrip: true);

  /// Moves the current trip to past trips (it stays out of the baseline), so
  /// the next one can be planned.
  void archiveTrip() {
    final t = state.trip;
    if (t == null) return;
    state = state.copyWith(
        clearTrip: true,
        pastTrips: [t, for (final p in state.pastTrips) if (p.key != t.key) p]
          ..sort((a, b) => b.departure.compareTo(a.departure)));
  }

  void removePastTrip(String key) =>
      state = state.copyWith(pastTrips: [for (final p in state.pastTrips) if (p.key != key) p]);

  /// Puts a removed past trip back (Undo).
  void restorePastTrip(TripPlan t) => state = state.copyWith(
      pastTrips: [t, for (final p in state.pastTrips) if (p.key != t.key) p]
        ..sort((a, b) => b.departure.compareTo(a.departure)));

  // Shift: a whole range back to "no shift" (e.g. clearing a rota).
  void clearShifts(DateTime from, int days) {
    final start = dayOnly(from);
    final end = start.add(Duration(days: days));
    state = state.copyWith(shifts: [for (final s in state.shifts) if (s.date.isBefore(start) || !s.date.isBefore(end)) s]);
  }

  // Event-based suggestions
  void dismissSuggestion(String key) =>
      state = state.copyWith(dismissedSuggestions: {...state.dismissedSuggestions, key});

  // Shift: correct how a sleep was classified ("night", "day", "nap"); null = back to detected.
  void setSleepLabel(DateTime bedtime, String? label) {
    final labels = {...state.sleepLabels}..remove(sleepKey(bedtime));
    if (label != null) labels[sleepKey(bedtime)] = label;
    state = state.copyWith(sleepLabels: labels);
  }

  // Athlete planner: plan a day ("rest", "easy", "moderate", "hard"); null clears it.
  void planTraining(DateTime day, String? level) {
    final plan = {...state.plannedTraining}..remove(dayKey(day));
    if (level != null) plan[dayKey(day)] = level;
    state = state.copyWith(plannedTraining: plan);
  }

  // Couple / Elderly / Baby
  void updateCouple(CouplePlan Function(CouplePlan c) change) => state = state.copyWith(couple: change(state.couple));
  void updateElderly(ElderlyPlan Function(ElderlyPlan e) change) => state = state.copyWith(elderly: change(state.elderly));
  void updateBaby(BabyPlan Function(BabyPlan b) change) => state = state.copyWith(baby: change(state.baby));
}

// ───────────────────────── Actions ─────────────────────────

final personalizationControllerProvider = Provider<PersonalizationController>(PersonalizationController.new);

/// The only place in this module that changes the mode, goal or schedule, so
/// every screen switches modes the same way. The mode itself is saved through
/// [AuthService.setMode], which stores it on the signed-in account and applies
/// the role rules (users can't pick Doctor, doctors can't leave it).
class PersonalizationController {
  PersonalizationController(this._ref);
  final Ref _ref;

  AuthService get _auth => _ref.read(authServiceProvider);

  /// Saves [prefs] for [mode], makes it the active mode and applies [schedule].
  /// Returns false (and changes nothing) when this account may not use [mode].
  bool activate(SleepMode mode, {required ModePreferences prefs, required SleepSchedule schedule}) {
    if (!_auth.setMode(mode.id, goalHours: prefs.goalHours)) return false;
    _ref.read(modePreferencesProvider.notifier).save(mode.id, prefs);
    _ref.read(scheduleProvider.notifier).state = schedule;
    return true;
  }

  /// Switches to [mode] with the goal and settings saved for it earlier (or its
  /// defaults). Schedule, routine, care contacts and every other mode's
  /// preferences are kept. Returns false when this account may not use [mode].
  bool switchTo(SleepMode mode) {
    final prefs = _ref.read(modePreferencesProvider.notifier).of(mode);
    return _auth.setMode(mode.id, goalHours: prefs.goalHours);
  }

  void setSchedule(SleepSchedule schedule) => _ref.read(scheduleProvider.notifier).state = schedule;
}
