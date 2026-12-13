import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/guardian.dart';
import '../models/sensor_packet.dart';
import '../models/sleep_mode.dart';
import '../models/sleep_night.dart';
import '../models/user_profile.dart';
import 'account_store.dart';
import 'api_client.dart';
import 'mock_repository.dart';
import 'mock_sensor_service.dart';

final apiClientProvider = Provider<ApiClient>((ref) => ApiClient());

// ───────────── Module 1 · Users & devices ─────────────

/// The signed-in user. Empty until login / registration succeeds
/// (see `features/user_management/auth_service.dart`).
final userProvider = StateProvider<UserProfile>((ref) => UserProfile.empty);

/// Small settings saved on the device (browser storage on web). Loaded in
/// main() before the app starts, then provided here.
final prefsProvider = Provider<SharedPreferences>((ref) => throw UnimplementedError('prefsProvider is set in main()'));

/// Key: the user has already seen onboarding, so it only shows on first launch.
const kOnboardingSeenKey = 'onboarding_seen';

/// Starts empty: the user pairs their own mattress (see device_setup_screen).
final devicesProvider = StateProvider<List<PairedDevice>>((ref) => const []);

/// On/off settings of the signed-in account (notification categories, data
/// sharing, units). Saved on the device per account and reloaded when another
/// account signs in. Shown in Settings (Profile → Settings).
final settingsProvider = NotifierProvider<SettingsNotifier, Map<String, bool>>(SettingsNotifier.new);

class SettingsNotifier extends Notifier<Map<String, bool>> {
  static const defaults = <String, bool>{
    // Master switch for NUVIA's notifications on this phone (alarms are separate).
    'notifications_enabled': true,
    'guardian_alerts': true,
    'morning_report': true,
    'weekly_summary': false,
    'share_doctor': false,
    'improve_models': true,
    'metric_units': true,
  };

  static const storePrefix = 'settings_v1:';

  String _email = '';

  @override
  Map<String, bool> build() {
    _email = ref.watch(userProvider.select((u) => u.email.trim().toLowerCase()));
    final saved = readAccountJson(ref, storePrefix, _email);
    return {
      for (final e in defaults.entries) e.key: saved[e.key] is bool ? saved[e.key] as bool : e.value,
    };
  }

  void toggle(String key) => set(key, !(state[key] ?? false));

  void set(String key, bool value) {
    if (state[key] == value) return;
    state = {...state, key: value};
    writeAccountJson(ref, storePrefix, _email, state);
  }
}

/// Index into the language list. The app is English-only for now (there are no
/// translations yet), so Settings shows the language without a selector.
final languageProvider = StateProvider<int>((ref) => 0); // 0 = English, 1 = العربية

// ───────────── Module 2 · Live monitoring ─────────────

final sensorServiceProvider = Provider<MockSensorService>((ref) => MockSensorService());

/// Last 60 seconds of 1 Hz packets (newest last).
final liveWindowProvider = StreamProvider<List<SensorPacket>>(
  (ref) => ref.watch(sensorServiceProvider).watchPackets(),
);

/// Last 4 seconds of raw ADXL355 samples at 50 Hz (newest last).
final accelProvider = StreamProvider<List<Accel>>(
  (ref) => ref.watch(sensorServiceProvider).watchAccel(),
);

/// Which sensor the Live tab is showing (0 ADXL355 … 4 SGP30).
final selectedSensorProvider = StateProvider<int>((ref) => 0);

final alarmOnProvider = StateProvider<bool>((ref) => true);
final bedtimeReminderOnProvider = StateProvider<bool>((ref) => true);

class SessionState {
  const SessionState({required this.active, this.startedAt});
  final bool active;
  final DateTime? startedAt;
}

final sessionProvider = NotifierProvider<SessionNotifier, SessionState>(SessionNotifier.new);

class SessionNotifier extends Notifier<SessionState> {
  @override
  SessionState build() => SessionState(
        active: true,
        startedAt: DateTime.now().subtract(const Duration(hours: 2, minutes: 14)),
      );

  void toggle() => state = state.active
      ? const SessionState(active: false)
      : SessionState(active: true, startedAt: DateTime.now());
}

// ───────────── Module 3 · History & analytics ─────────────

final historyProvider = Provider<List<SleepNight>>((ref) => MockRepository.nights(35));
final selectedNightProvider = StateProvider<int>((ref) => 0);

// ───────────── Module 4 · Personalization ─────────────

final modesProvider = Provider<List<SleepMode>>((ref) => MockRepository.modes);

/// Modes a normal user may pick. Doctor mode belongs to doctor accounts only.
final userModesProvider = Provider<List<SleepMode>>(
  (ref) => ref.watch(modesProvider).where((m) => m.id != kDoctorModeId).toList(),
);

const kDoctorModeId = 'doctor';

/// The mode used before anyone signs in, and for accounts saved with a mode
/// that no longer exists (Standard was removed: it is not one of the SRS modes).
/// Users pick their own mode at sign-up, so this is only a safe placeholder.
const kDefaultModeId = 'student';

/// [id] if it is still one of NUVIA's modes, otherwise [kDefaultModeId].
String knownModeId(String? id) =>
    id != null && MockRepository.modes.any((m) => m.id == id) ? id : kDefaultModeId;

final activeModeIdProvider = StateProvider<String>((ref) => kDefaultModeId);
final activeModeProvider = Provider<SleepMode>((ref) {
  final id = ref.watch(activeModeIdProvider);
  final modes = ref.watch(modesProvider);
  return modes.firstWhere((m) => m.id == id, orElse: () => modes.firstWhere((m) => m.id == kDefaultModeId));
});

final sleepGoalProvider = StateProvider<double>((ref) => 8);

class SleepSchedule {
  const SleepSchedule(this.bedtime, this.wake);
  final TimeOfDay bedtime;
  final TimeOfDay wake;
}

final scheduleProvider = StateProvider<SleepSchedule>(
  (ref) => const SleepSchedule(TimeOfDay(hour: 23, minute: 0), TimeOfDay(hour: 7, minute: 0)),
);

// ───────────── Module 5 · AI & Guardians ─────────────

final guardiansProvider = NotifierProvider<GuardiansNotifier, Map<String, bool>>(GuardiansNotifier.new);

class GuardiansNotifier extends Notifier<Map<String, bool>> {
  @override
  Map<String, bool> build() => {'asthma': true, 'nightmare': true};
  void toggle(String key) => state = {...state, key: !(state[key] ?? false)};
}

final alertsProvider = NotifierProvider<AlertsNotifier, List<GuardianAlert>>(AlertsNotifier.new);

class AlertsNotifier extends Notifier<List<GuardianAlert>> {
  @override
  List<GuardianAlert> build() => MockRepository.alerts();

  void markReviewed(String id) =>
      state = [for (final a in state) a.id == id ? a.copyWith(reviewed: true) : a];
}

final unreadAlertsProvider = Provider<int>(
  (ref) => ref.watch(alertsProvider).where((a) => !a.reviewed).length,
);

final insightsProvider = Provider<List<Insight>>((ref) => MockRepository.insights);

final planProvider = NotifierProvider<PlanNotifier, List<PlanStep>>(PlanNotifier.new);

class PlanNotifier extends Notifier<List<PlanStep>> {
  @override
  List<PlanStep> build() => MockRepository.plan;
  void toggle(int i) => state = [
        for (var k = 0; k < state.length; k++) k == i ? state[k].toggled() : state[k],
      ];
}

final journalProvider = NotifierProvider<JournalNotifier, List<JournalEntry>>(JournalNotifier.new);

class JournalNotifier extends Notifier<List<JournalEntry>> {
  @override
  List<JournalEntry> build() {
    final now = DateTime.now();
    return [
      JournalEntry(
        date: now.subtract(const Duration(days: 1)),
        caffeineCups: 2,
        exerciseMin: 35,
        stress: 3,
        screenMin: 60,
      ),
      JournalEntry(
        date: now.subtract(const Duration(days: 2)),
        caffeineCups: 3,
        exerciseMin: 0,
        stress: 4,
        screenMin: 120,
        note: 'Late coffee while studying',
      ),
    ];
  }

  void add(JournalEntry e) => state = [e, ...state];
}
