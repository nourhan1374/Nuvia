import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/providers.dart';
import '../../../core/models/sleep_mode.dart';
import '../../user_management/auth_service.dart';
import '../logic/mode_recommender.dart';
import '../logic/schedule_math.dart';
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
}

/// Looks a mode up by id, falling back to the first (Standard) mode.
SleepMode modeById(List<SleepMode> modes, String id) =>
    modes.firstWhere((m) => m.id == id, orElse: () => modes.first);

// ───────────────────────── Nightly routine ─────────────────────────

final sleepRoutineProvider = NotifierProvider<SleepRoutineNotifier, SleepRoutine>(SleepRoutineNotifier.new);

class SleepRoutineNotifier extends Notifier<SleepRoutine> {
  @override
  SleepRoutine build() => const SleepRoutine();

  void apply(SleepRoutine Function(SleepRoutine current) change) => state = change(state);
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
  Map<String, List<CareContact>> build() => const {
        'elderly': [
          CareContact(id: 'e1', name: 'Sara', relation: 'Daughter', access: CareAccess.summary, consented: true),
        ],
        'baby': [
          CareContact(id: 'b1', name: 'Omar', relation: 'Second parent', access: CareAccess.full),
        ],
        'caretaker': [
          CareContact(id: 'c1', name: 'Mom', relation: 'Mother', access: CareAccess.full, consented: true),
          CareContact(id: 'c2', name: 'Grandpa', relation: 'Grandfather', access: CareAccess.alertsOnly),
        ],
      };

  List<CareContact> of(String modeId) => state[modeId] ?? const [];

  /// Adds a pending invite. Sharing starts only after the person accepts.
  CareContact invite(String modeId, {required String name, required String relation, required CareAccess access}) {
    final contact = CareContact(
      id: '${modeId}_${DateTime.now().microsecondsSinceEpoch}',
      name: name.trim(),
      relation: relation.trim(),
      access: access,
    );
    state = {...state, modeId: [...of(modeId), contact]};
    return contact;
  }

  void setAccess(String modeId, String contactId, CareAccess access) => state = {
        ...state,
        modeId: [for (final c in of(modeId)) c.id == contactId ? c.copyWith(access: access) : c],
      };

  void remove(String modeId, String contactId) => state = {
        ...state,
        modeId: [for (final c in of(modeId)) if (c.id != contactId) c],
      };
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
