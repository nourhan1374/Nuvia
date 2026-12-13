import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/api/providers.dart';
import '../logic/mode_insights.dart';
import '../state/mode_insight_providers.dart';
import '../state/personalization_providers.dart';
import 'reminder_planner.dart';
import 'reminder_scheduler.dart';

/// The device's notification scheduler. Unsupported by default (web, desktop,
/// tests); `main.dart` puts in the real one on Android and iOS.
final reminderSchedulerProvider = Provider<ReminderScheduler>((ref) => const UnsupportedReminderScheduler());

/// What the Routine card shows about phone reminders.
@immutable
class ReminderStatus {
  const ReminderStatus({this.permission = ReminderPermission.unknown, this.scheduled = 0, this.next, this.error});
  final ReminderPermission permission;
  final int scheduled;
  final PlannedReminder? next;
  final String? error;

  ReminderStatus copyWith(
          {ReminderPermission? permission,
          int? scheduled,
          PlannedReminder? next,
          bool clearNext = false,
          String? error}) =>
      ReminderStatus(
        permission: permission ?? this.permission,
        scheduled: scheduled ?? this.scheduled,
        next: clearNext ? null : next ?? this.next,
        error: error,
      );
}

final reminderStatusProvider = StateProvider<ReminderStatus>((ref) => const ReminderStatus());

/// Keeps the phone's scheduled reminders equal to what the signed-in user's
/// settings call for:
/// * any change to the schedule, routine, trip, rota or mode settings
///   re-plans the next 7 days;
/// * reminders that are no longer wanted, or whose time or text changed, are
///   cancelled; missing ones are scheduled. Ids are fixed per kind and day, so
///   nothing is ever scheduled twice;
/// * signing out cancels them all (another person may use the phone next);
/// * coming back to the app re-plans, which also catches time-zone and clock
///   changes.
class ReminderSync with WidgetsBindingObserver {
  ReminderSync(this._ref);
  final Ref _ref;

  Timer? _debounce;
  bool _observing = false;
  bool _running = false;
  bool _again = false;

  ReminderScheduler get _scheduler => _ref.read(reminderSchedulerProvider);

  /// Schedules a sync shortly, so several quick changes cause one sync.
  void requestSync() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () => unawaited(syncNow()));
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) requestSync();
  }

  /// The reminders that should exist now for the signed-in user.
  List<PlannedReminder> plan(DateTime now) {
    final user = _ref.read(userProvider);
    if (user.email.trim().isEmpty || user.isDoctor) return const [];
    // Settings → Notifications & alarms: the master switch pauses every reminder.
    if (!(_ref.read(settingsProvider)['notifications_enabled'] ?? true)) return const [];
    final schedule = _ref.read(scheduleProvider);
    final programs = _ref.read(modeProgramsProvider);
    // Mode reminders follow the active mode: a saved trip or rota only sends
    // reminders while Travel or Shift Worker is the mode in use.
    final modeId = _ref.read(activeModeIdProvider);
    return planReminders(
      now: now,
      bedtime: schedule.bedtime,
      windDownLeadMin: _ref.read(sleepRoutineProvider).windDownLeadMin,
      windDownOn: _ref.read(bedtimeReminderOnProvider),
      jetLag: programs.trip == null ? const <JetLagDay>[] : _ref.read(jetLagPlanProvider),
      jetLagOn: modeId == 'travel' && _ref.read(modePrefsProvider('travel')).isOn('Daily shift reminder'),
      shifts: programs.shifts,
      napOn: modeId == 'shift' && _ref.read(modePrefsProvider('shift')).isOn('Pre-shift nap'),
      shiftGoalHours: _ref.read(modePrefsProvider('shift')).goalHours,
    );
  }

  /// Brings the device in line with [plan]. Safe to call any time; calls
  /// that overlap run one after the other.
  Future<void> syncNow() async {
    if (_running) {
      _again = true;
      return;
    }
    _running = true;
    try {
      do {
        _again = false;
        await _syncOnce();
      } while (_again);
    } finally {
      _running = false;
    }
  }

  Future<void> _syncOnce() async {
    final scheduler = _scheduler;
    final status = _ref.read(reminderStatusProvider.notifier);
    if (!scheduler.isSupported) {
      status.state = const ReminderStatus(permission: ReminderPermission.unsupported);
      return;
    }
    try {
      final wanted = plan(_ref.read(clockProvider)());
      final pending = [
        for (final p in await scheduler.pending())
          if (ReminderKind.ofId(p.id) != null) p
      ];
      final permission = await scheduler.permission();

      // Without permission (or signed out) nothing of ours stays scheduled.
      final keep =
          permission == ReminderPermission.granted ? {for (final r in wanted) r.id: r} : <int, PlannedReminder>{};
      final have = {for (final p in pending) p.id: p.fingerprint};
      for (final p in pending) {
        final w = keep[p.id];
        if (w == null || w.fingerprint != p.fingerprint) await scheduler.cancel(p.id);
      }
      for (final r in keep.values) {
        if (have[r.id] != r.fingerprint) await scheduler.schedule(r);
      }
      status.state = ReminderStatus(
        permission: permission,
        scheduled: keep.length,
        next: keep.isEmpty ? null : (keep.values.toList()..sort((a, b) => a.at.compareTo(b.at))).first,
      );
    } catch (e) {
      status.state = status.state.copyWith(error: "Couldn't update phone reminders. They will be retried.");
    }
  }

  /// Asks for permission (from a tap on "Allow"), then syncs.
  Future<ReminderPermission> requestPermission() async {
    final result = await _scheduler.requestPermission();
    await syncNow();
    return result;
  }

  /// Starts listening for the app coming back to the foreground.
  void observeLifecycle() {
    if (_observing) return;
    WidgetsBinding.instance.addObserver(this);
    _observing = true;
  }

  void dispose() {
    _debounce?.cancel();
    // Only unregister what was registered: where reminders are unsupported
    // (web, desktop, tests) no observer was added and no binding may exist.
    if (_observing) WidgetsBinding.instance.removeObserver(this);
    _observing = false;
  }
}

/// Created with `authServiceProvider`, like the settings sync.
final reminderSyncProvider = Provider<ReminderSync>((ref) {
  final sync = ReminderSync(ref);
  void again(Object? _, Object? __) => sync.requestSync();
  ref.listen(userProvider, again);
  ref.listen(scheduleProvider, again);
  ref.listen(sleepRoutineProvider, again);
  ref.listen(bedtimeReminderOnProvider, again);
  ref.listen(modeProgramsProvider, again);
  ref.listen(modePreferencesProvider, again);
  ref.listen(activeModeIdProvider, again);
  ref.listen<bool?>(settingsProvider.select((s) => s['notifications_enabled']), again);
  if (ref.read(reminderSchedulerProvider).isSupported) {
    sync.observeLifecycle();
    unawaited(ref.read(reminderSchedulerProvider).init().then((_) => sync.requestSync()));
  }
  ref.onDispose(sync.dispose);
  return sync;
});
