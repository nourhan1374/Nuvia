import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nuvia/core/api/mock_repository.dart';
import 'package:nuvia/core/api/providers.dart';
import 'package:nuvia/core/models/sleep_mode.dart';
import 'package:nuvia/core/models/sleep_night.dart';
import 'package:nuvia/core/models/user_profile.dart';
import 'package:nuvia/features/personalization/logic/mode_recommender.dart';
import 'package:nuvia/features/personalization/logic/schedule_math.dart';
import 'package:nuvia/features/personalization/state/personalization_models.dart';
import 'package:nuvia/features/personalization/state/personalization_providers.dart';
import 'package:nuvia/features/user_management/auth_service.dart';

/// A minimal night that starts at [bedtime] and lasts [inBedMin] with no awake time.
SleepNight _night(DateTime bedtime, {int inBedMin = 480}) => SleepNight(
      date: bedtime.add(Duration(minutes: inBedMin)),
      score: 80,
      timeInBedMin: inBedMin,
      bedtime: bedtime,
      stages: [StageSegment(SleepStage.light, 0, inBedMin.toDouble())],
      heartRate: const [60],
      respiration: const [15],
      movement: const [0.1],
      soundDb: const [35],
      temperature: const [22],
      humidity: const [45],
      tvoc: const [120],
      eco2: const [600],
      snoreEvents: 0,
      coughEvents: 0,
      bedExits: 0,
      avgLoadKg: 60,
    );

/// [count] nights (index 0 = most recent) all going to bed at [hour]:[minute].
List<SleepNight> _nightsAt(int hour, int minute, {int count = 7, int inBedMin = 480}) => [
      for (var i = 0; i < count; i++) _night(DateTime(2026, 11, 20 - i, hour, minute), inBedMin: inBedMin),
    ];

void main() {
  group('schedule math', () {
    test('hours in a window that crosses midnight', () {
      expect(hoursInWindow(const TimeOfDay(hour: 23, minute: 0), const TimeOfDay(hour: 7, minute: 0)), 8);
      expect(hoursInWindow(const TimeOfDay(hour: 22, minute: 30), const TimeOfDay(hour: 6, minute: 45)), 8.25);
    });

    test('hours in a same-day window (day sleepers)', () {
      expect(hoursInWindow(const TimeOfDay(hour: 8, minute: 30), const TimeOfDay(hour: 15, minute: 30)), 7);
    });

    test('equal bedtime and wake time is a full day', () {
      expect(hoursInWindow(const TimeOfDay(hour: 7, minute: 0), const TimeOfDay(hour: 7, minute: 0)), 24);
    });

    test('shiftTime wraps around midnight both ways', () {
      expect(shiftTime(const TimeOfDay(hour: 0, minute: 10), -30), const TimeOfDay(hour: 23, minute: 40));
      expect(shiftTime(const TimeOfDay(hour: 23, minute: 50), 20), const TimeOfDay(hour: 0, minute: 10));
    });

    test('suggested bedtime leaves the goal plus time to fall asleep', () {
      expect(suggestedBedtime(const TimeOfDay(hour: 7, minute: 0), 8), const TimeOfDay(hour: 22, minute: 45));
      expect(suggestedBedtime(const TimeOfDay(hour: 6, minute: 30), 7.5), const TimeOfDay(hour: 22, minute: 45));
    });

    test('deviation treats 00:30 as 90 minutes after 23:00', () {
      expect(signedDeviation(30, 23 * 60), 90);
      expect(signedDeviation(22 * 60 + 30, 23 * 60), -30);
      expect(signedDeviation(23 * 60, 23 * 60), 0);
    });
  });

  group('schedule insights', () {
    test('perfectly regular nights on plan', () {
      final i = ScheduleInsights.compute(
        history: _nightsAt(23, 0),
        plannedBedtime: const TimeOfDay(hour: 23, minute: 0),
        goalHours: 8,
      );
      expect(i.nights, 7);
      expect(i.deviationsMin, everyElement(0));
      expect(i.onScheduleNights, 7);
      expect(i.goalMetNights, 7);
      expect(i.consistency, 100);
      expect(i.averageBedtime, const TimeOfDay(hour: 23, minute: 0));
      expect(i.averageSleepHours, closeTo(8, 0.001));
    });

    test('late nights after midnight are reported as late, with a tip', () {
      final i = ScheduleInsights.compute(
        history: _nightsAt(0, 15, inBedMin: 400),
        plannedBedtime: const TimeOfDay(hour: 23, minute: 0),
        goalHours: 8,
      );
      expect(i.averageDeviationMin, 75);
      expect(i.onScheduleNights, 0);
      expect(i.goalMetNights, 0);
      expect(i.averageBedtime, const TimeOfDay(hour: 0, minute: 15));
      final tip = ScheduleInsights.tip(i, windDownStart: const TimeOfDay(hour: 22, minute: 30));
      expect(tip, contains('later than planned'));
      expect(tip, contains('22:30'));
    });

    test('no history gives an empty insight', () {
      final i = ScheduleInsights.compute(
        history: const [],
        plannedBedtime: const TimeOfDay(hour: 23, minute: 0),
        goalHours: 8,
      );
      expect(i.isEmpty, isTrue);
    });

    test('mock history produces values in range', () {
      final i = ScheduleInsights.compute(
        history: MockRepository.nights(35),
        plannedBedtime: const TimeOfDay(hour: 23, minute: 0),
        goalHours: 8,
      );
      expect(i.nights, 7);
      expect(i.deviationsMin.length, 7);
      expect(i.consistency, inInclusiveRange(0, 100));
      expect(i.onScheduleNights, inInclusiveRange(0, 7));
    });
  });

  group('mode suggestion', () {
    test('suggests by age', () {
      expect(suggestMode(age: 70, history: const [])?.modeId, 'elderly');
      expect(suggestMode(age: 20, history: const [])?.modeId, 'student');
      expect(suggestMode(age: 40, history: const []), isNull);
    });

    test('mostly daytime sleep suggests Shift Worker first', () {
      expect(suggestMode(age: 20, history: _nightsAt(9, 0))?.modeId, 'shift');
    });
  });

  group('mode preferences', () {
    test('defaults: first setting on, others off', () {
      final student = MockRepository.modes.firstWhere((m) => m.id == 'student');
      final p = ModePreferences.defaultsFor(student);
      expect(p.goalHours, student.defaultGoalHours);
      expect(p.settings[student.settings.first], isTrue);
      expect(p.enabledCount, 1);
    });

    test('accessibility settings start on', () {
      final elderly = MockRepository.modes.firstWhere((m) => m.id == 'elderly');
      expect(ModePreferences.defaultsFor(elderly).settings['Large text'], isTrue);
    });
  });

  group('personalization providers', () {
    late ProviderContainer c;
    setUp(() => c = ProviderContainer());
    tearDown(() => c.dispose());

    test('activate stores preferences and updates shared state', () {
      final athlete = c.read(modesProvider).firstWhere((m) => m.id == 'athlete');
      const schedule = SleepSchedule(TimeOfDay(hour: 22, minute: 0), TimeOfDay(hour: 6, minute: 30));
      const prefs = ModePreferences(goalHours: 9, settings: {'Post-workout wind down': true, 'Recovery alerts': true});

      c.read(personalizationControllerProvider).activate(athlete, prefs: prefs, schedule: schedule);

      expect(c.read(activeModeIdProvider), 'athlete');
      expect(c.read(activeModeProvider).name, 'Athlete');
      expect(c.read(sleepGoalProvider), 9);
      expect(c.read(scheduleProvider).bedtime, const TimeOfDay(hour: 22, minute: 0));
      expect(c.read(modePreferencesProvider.notifier).of(athlete), prefs);
    });

    test('switching back restores the saved goal', () {
      final modes = c.read(modesProvider);
      final student = modes.firstWhere((m) => m.id == 'student');
      final standard = modes.firstWhere((m) => m.id == 'standard');
      final ctrl = c.read(personalizationControllerProvider);

      ctrl.activate(student,
          prefs: ModePreferences.defaultsFor(student).copyWith(goalHours: 6.5), schedule: c.read(scheduleProvider));
      ctrl.switchTo(standard);
      expect(c.read(sleepGoalProvider), standard.defaultGoalHours);
      ctrl.switchTo(student);
      expect(c.read(sleepGoalProvider), 6.5);
    });

    test('wind-down and smart-wake times follow the routine', () {
      c.read(scheduleProvider.notifier).state =
          const SleepSchedule(TimeOfDay(hour: 23, minute: 0), TimeOfDay(hour: 7, minute: 0));
      c.read(sleepRoutineProvider.notifier).apply((r) => r.copyWith(windDownLeadMin: 45, smartWakeWindowMin: 30));
      expect(c.read(windDownStartProvider), const TimeOfDay(hour: 22, minute: 15));
      expect(c.read(smartWakeStartProvider), const TimeOfDay(hour: 6, minute: 30));
    });

    test('care contacts: invite starts pending, access can change, remove works', () {
      final n = c.read(careContactsProvider.notifier);
      final before = n.of('elderly').length;
      final added = n.invite('elderly', name: '  Ali ', relation: 'Son', access: CareAccess.alertsOnly);

      expect(added.name, 'Ali');
      expect(added.consented, isFalse);
      expect(n.of('elderly').length, before + 1);

      n.setAccess('elderly', added.id, CareAccess.alertsOnly);
      expect(n.of('elderly').last.access, CareAccess.alertsOnly);

      // CR03: a caregiver never gets full physiological data.
      n.setAccess('elderly', added.id, CareAccess.full);
      expect(n.of('elderly').last.access, CareAccess.summary);
      // A second parent in Baby & Parent may get the full child view.
      final parent = n.invite('baby', name: 'Omar', relation: 'Second parent', access: CareAccess.full);
      expect(parent.access, CareAccess.full);

      n.remove('elderly', added.id);
      expect(n.of('elderly').length, before);
    });

    test('switching mode is saved per account and keeps other data', () async {
      final auth = c.read(authServiceProvider);
      final modes = c.read(modesProvider);
      SleepMode byId(String id) => modes.firstWhere((m) => m.id == id);
      final ctrl = c.read(personalizationControllerProvider);

      await auth.register(email: 'a@x.com', password: 'Abcdef1!', profile: UserProfile.empty.copyWith(email: 'a@x.com'));
      auth.setMode('student', goalHours: 7.5); // sign-up choice
      const schedule = SleepSchedule(TimeOfDay(hour: 22, minute: 30), TimeOfDay(hour: 6, minute: 30));
      ctrl.setSchedule(schedule);
      c.read(careContactsProvider.notifier).invite('elderly', name: 'Ali', relation: 'Son', access: CareAccess.summary);
      final contacts = c.read(careContactsProvider.notifier).of('elderly').length;

      expect(ctrl.switchTo(byId('athlete')), isTrue);
      expect(c.read(activeModeIdProvider), 'athlete');
      expect(c.read(sleepGoalProvider), byId('athlete').defaultGoalHours);
      expect(ctrl.switchTo(byId('elderly')), isTrue); // repeatable
      expect(ctrl.switchTo(byId('doctor')), isFalse); // role rule still applies
      expect(c.read(activeModeIdProvider), 'elderly');

      // Nothing else was reset.
      expect(c.read(scheduleProvider).bedtime, schedule.bedtime);
      expect(c.read(careContactsProvider.notifier).of('elderly').length, contacts);
      expect(c.read(userProvider).email, 'a@x.com');

      // Another user keeps their own mode; the first user's mode survives sign-out.
      auth.logout();
      await auth.register(email: 'b@x.com', password: 'Abcdef1!', profile: UserProfile.empty.copyWith(email: 'b@x.com'));
      auth.setMode('couple');
      auth.logout();
      await auth.login('a@x.com', 'Abcdef1!');
      expect(c.read(activeModeIdProvider), 'elderly');
      auth.logout();
      await auth.login('b@x.com', 'Abcdef1!');
      expect(c.read(activeModeIdProvider), 'couple');
    });

    test('suggests Elderly mode for an older user until it is active', () {
      c.read(userProvider.notifier).state = UserProfile.empty.copyWith(birthDate: DateTime(1950, 1, 1));
      expect(c.read(modeSuggestionProvider)?.$1.id, 'elderly');

      c.read(activeModeIdProvider.notifier).state = 'elderly';
      expect(c.read(modeSuggestionProvider), isNull);
    });
  });
}
