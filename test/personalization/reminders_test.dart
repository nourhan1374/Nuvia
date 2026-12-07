import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nuvia/core/api/providers.dart';
import 'package:nuvia/core/models/user_profile.dart';
import 'package:nuvia/features/personalization/logic/mode_insights.dart';
import 'package:nuvia/features/personalization/reminders/reminder_planner.dart';
import 'package:nuvia/features/personalization/reminders/reminder_scheduler.dart';
import 'package:nuvia/features/personalization/reminders/reminder_sync.dart';
import 'package:nuvia/features/personalization/state/mode_insight_providers.dart';
import 'package:nuvia/features/personalization/state/mode_programs.dart';
import 'package:nuvia/features/user_management/auth_service.dart';

// Local phone reminders: what is planned, and how the sync keeps the device's
// scheduled notifications in line (with a fake scheduler instead of Android).

final today = DateTime(2026, 12, 7);
final noon = DateTime(2026, 12, 7, 12);

/// Records what would be scheduled on the device.
class FakeScheduler implements ReminderScheduler {
  FakeScheduler({this.granted = true});
  bool granted;
  final Map<int, PlannedReminder> scheduled = {};
  int scheduleCalls = 0;
  int cancelCalls = 0;

  @override
  bool get isSupported => true;
  @override
  Future<void> init() async {}
  @override
  Future<ReminderPermission> permission() async => granted ? ReminderPermission.granted : ReminderPermission.denied;
  @override
  Future<ReminderPermission> requestPermission() async => permission();
  @override
  Future<List<PendingReminder>> pending() async =>
      [for (final r in scheduled.values) PendingReminder(r.id, r.fingerprint)];
  @override
  Future<void> schedule(PlannedReminder r) async {
    scheduleCalls++;
    scheduled[r.id] = r; // same id replaces, as on the device
  }

  @override
  Future<void> cancel(int id) async {
    cancelCalls++;
    scheduled.remove(id);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('local reminders', () {
    test('wind-down, jet-lag and nap reminders: times, unique ids, only future ones', () {
      final trip = TripPlan(
          destination: 'Tokyo',
          departure: today.add(const Duration(days: 3)),
          returnDate: today.add(const Duration(days: 9)),
          destinationOffsetMin: 540,
          homeOffsetMin: 120);
      final plan = planReminders(
        now: noon,
        bedtime: const TimeOfDay(hour: 23, minute: 0),
        windDownLeadMin: 30,
        windDownOn: true,
        jetLag: jetLagPlan(trip, const TimeOfDay(hour: 23, minute: 0), const TimeOfDay(hour: 7, minute: 0)),
        jetLagOn: true,
        shifts: [ShiftEntry(today.add(const Duration(days: 1)), ShiftType.night)],
        napOn: true,
        shiftGoalHours: 7,
      );
      final windDown = plan.where((r) => r.kind == ReminderKind.windDown).toList();
      expect(windDown.first.at, DateTime(2026, 12, 7, 22, 30));
      expect(windDown.length, 8);
      final jet = plan.where((r) => r.kind == ReminderKind.jetLag).toList();
      expect(jet.length, 3); // the 3 days before departure fall in the next week
      expect(jet.first.at, DateTime(2026, 12, 7, 20, 0)); // 2 h before the 1-h-earlier bedtime
      final nap = plan.singleWhere((r) => r.kind == ReminderKind.preShiftNap);
      expect(nap.at, DateTime(2026, 12, 8, 20, 15));
      expect(plan.map((r) => r.id).toSet().length, plan.length);
      expect(plan.every((r) => r.at.isAfter(noon)), isTrue);
    });

    test('a bedtime after midnight reminds the evening before', () {
      final plan = planReminders(
        now: noon,
        bedtime: const TimeOfDay(hour: 0, minute: 30),
        windDownLeadMin: 60,
        windDownOn: true,
        jetLag: const [],
        jetLagOn: false,
        shifts: const [],
        napOn: false,
        shiftGoalHours: 7,
      );
      expect(plan.first.at, DateTime(2026, 12, 7, 23, 30));
    });

    test('sync: schedules, reschedules only what changed, no duplicates, cancels on sign-out', () async {
      final fake = FakeScheduler();
      final c = ProviderContainer(overrides: [
        reminderSchedulerProvider.overrideWithValue(fake),
        clockProvider.overrideWithValue(() => noon),
      ]);
      addTearDown(c.dispose);
      final auth = c.read(authServiceProvider);
      final sync = c.read(reminderSyncProvider);

      await sync.syncNow();
      expect(fake.scheduled, isEmpty); // nobody signed in

      await auth.register(
          email: 'r@x.com', password: 'Abcdef1!', profile: UserProfile.empty.copyWith(email: 'r@x.com'));
      await sync.syncNow();
      expect(fake.scheduled.length, 8);
      expect(c.read(reminderStatusProvider).scheduled, 8);

      await sync.syncNow(); // nothing changed → nothing rescheduled
      final calls = fake.scheduleCalls;
      await sync.syncNow();
      expect(fake.scheduleCalls, calls);

      c.read(scheduleProvider.notifier).state =
          const SleepSchedule(TimeOfDay(hour: 22, minute: 0), TimeOfDay(hour: 6, minute: 0));
      await sync.syncNow();
      expect(fake.scheduled.length, 8); // replaced, not added
      expect(fake.scheduled.values.first.body, contains('22:00'));

      c.read(bedtimeReminderOnProvider.notifier).state = false;
      await sync.syncNow();
      expect(fake.scheduled, isEmpty);

      c.read(bedtimeReminderOnProvider.notifier).state = true;
      await sync.syncNow();
      expect(fake.scheduled.length, 8);
      auth.logout();
      await sync.syncNow();
      expect(fake.scheduled, isEmpty);
    });

    test('sync: without permission nothing is scheduled and the status says so', () async {
      final fake = FakeScheduler(granted: false);
      final c = ProviderContainer(overrides: [
        reminderSchedulerProvider.overrideWithValue(fake),
        clockProvider.overrideWithValue(() => noon),
      ]);
      addTearDown(c.dispose);
      final auth = c.read(authServiceProvider);
      await auth.register(
          email: 'd@x.com', password: 'Abcdef1!', profile: UserProfile.empty.copyWith(email: 'd@x.com'));
      final sync = c.read(reminderSyncProvider);
      await sync.syncNow();
      expect(fake.scheduled, isEmpty);
      expect(c.read(reminderStatusProvider).permission, ReminderPermission.denied);
      fake.granted = true;
      expect(await sync.requestPermission(), ReminderPermission.granted);
      expect(fake.scheduled.length, 8);
    });
  });
}
