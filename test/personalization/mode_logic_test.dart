import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nuvia/core/api/providers.dart';
import 'package:nuvia/core/models/guardian.dart';
import 'package:nuvia/core/models/sleep_night.dart';
import 'package:nuvia/core/models/user_profile.dart';
import 'package:nuvia/features/personalization/logic/mode_insights.dart';
import 'package:nuvia/features/personalization/state/mode_insight_providers.dart';
import 'package:nuvia/features/personalization/state/mode_programs.dart';
import 'package:nuvia/features/personalization/state/personalization_models.dart';
import 'package:nuvia/features/personalization/state/personalization_providers.dart';
import 'package:nuvia/features/user_management/auth_service.dart';

/// A night that ended on the morning of [morning], [minutes] long, with
/// optional wake segments (start, duration) and bed exits.
SleepNight night(
  DateTime morning, {
  int minutes = 480,
  int bedHour = 23,
  List<(double, double)> wakes = const [],
  int bedExits = 0,
  double hr = 58,
  double resp = 15,
  int restless = 2,
  int score = 80,
}) {
  final bedtime = DateTime(morning.year, morning.month, morning.day - (bedHour >= 12 ? 1 : 0), bedHour);
  final points = (minutes / 10).ceil();
  return SleepNight(
    date: DateTime(morning.year, morning.month, morning.day),
    score: score,
    timeInBedMin: minutes,
    bedtime: bedtime,
    stages: [
      const StageSegment(SleepStage.awake, 0, 0),
      StageSegment(SleepStage.light, 0, minutes.toDouble()),
      for (final (s, d) in wakes) StageSegment(SleepStage.awake, s, d),
    ],
    heartRate: List.filled(points, hr),
    respiration: List.filled(points, resp),
    movement: [for (var i = 0; i < points; i++) i < restless ? 0.8 : 0.1],
    soundDb: List.filled(points, 34),
    temperature: List.filled(points, 22),
    humidity: List.filled(points, 45),
    tvoc: List.filled(points, 120),
    eco2: List.filled(points, 600),
    snoreEvents: 0,
    coughEvents: 0,
    bedExits: bedExits,
    avgLoadKg: 60,
  );
}

final today = DateTime(2026, 12, 7);
List<SleepNight> week({int count = 10}) => [for (var i = 0; i < count; i++) night(today.subtract(Duration(days: i)))];

void main() {
  group('baseline (SR13, SR14, MR18)', () {
    test('needs the minimum number of valid nights', () {
      expect(PersonalBaseline.compute(week(count: kMinBaselineNights - 1)).ready, isFalse);
      expect(PersonalBaseline.compute(week(count: kMinBaselineNights)).ready, isTrue);
    });

    test('travel nights are left out', () {
      final trip = TripPlan(
        destination: 'Tokyo',
        departure: today.subtract(const Duration(days: 6)),
        returnDate: today.subtract(const Duration(days: 2)),
        destinationOffsetMin: 540,
        homeOffsetMin: 120,
      );
      final kept = baselineNights(week(), trip: trip);
      expect(kept.length, 10 - 4); // mornings 5,4,3,2 days ago were away
      expect(kept.any((n) => trip.isAway(n.date)), isFalse);
    });

    test('a single borderline night is not flagged, repeated nights are (SR15)', () {
      const range = RobustRange(1, 0.5);
      expect(persistentlyHigh([3, 1, 1], range, AlertSensitivity.standard), isFalse);
      expect(persistentlyHigh([3, 3, 1], range, AlertSensitivity.standard), isTrue);
      expect(persistentlyHigh([8, 1, 1], range, AlertSensitivity.standard), isTrue); // clearly confident
    });

    test('modes set their own alert sensitivity (SR18)', () {
      expect(AlertSensitivity.forMode('elderly'), AlertSensitivity.higher);
      expect(AlertSensitivity.forMode('athlete'), AlertSensitivity.lower);
      expect(AlertSensitivity.forMode('student'), AlertSensitivity.standard);
    });
  });

  group('student (MR04–MR07)', () {
    test('countdown, study period and a short night before an exam', () {
      final history = [
        night(today, minutes: 300), // short night before today's exam
        ...week().skip(1),
      ];
      final s = studentInsight(
        history: history,
        exams: [
          ExamEntry(id: '1', title: 'Physics', date: today),
          ExamEntry(id: '2', title: 'Maths', date: today.add(const Duration(days: 4)))
        ],
        journal: const [],
        now: today,
      );
      expect(s.daysToExam, 0);
      expect(s.inStudyPeriod, isTrue);
      expect(s.flags.single.exam.title, 'Physics');
      expect(s.flags.single.sleptMin, lessThan(360));
    });

    test('irregular bedtimes are flagged', () {
      final history = [
        for (var i = 0; i < 7; i++) night(today.subtract(Duration(days: i)), bedHour: i.isEven ? 21 : 2),
      ];
      final s = studentInsight(history: history, exams: const [], journal: const [], now: today);
      expect(s.irregular, isTrue);
      expect(studentInsight(history: week(), exams: const [], journal: const [], now: today).irregular, isFalse);
    });

    test('diary habits are compared with the next night, worded as associations', () {
      final history = [
        for (var i = 0; i < 6; i++) night(today.subtract(Duration(days: i)), score: i.isEven ? 60 : 85),
      ];
      // Entry on day D relates to the night ending D+1: late screens before the 60-score nights.
      final journal = [
        for (var i = 0; i < 6; i++)
          JournalEntry(
            date: today.subtract(Duration(days: i + 1)),
            caffeineCups: 1,
            exerciseMin: 0,
            stress: 2,
            screenMin: i.isEven ? 120 : 10,
          ),
      ];
      final s = studentInsight(history: history, exams: const [], journal: journal, now: today);
      final screens = s.links.firstWhere((l) => l.habit.contains('screens'));
      expect(screens.difference, closeTo(-25, 0.01));
      expect(screens.sentence, contains('possible association'));
    });
  });

  group('athlete (MR08–MR10)', () {
    test('recovery is an estimate against the baseline', () {
      final b = PersonalBaseline.compute(week());
      final good = recoveryFor(night(today, minutes: 540, hr: 55, restless: 0), b);
      final poor = recoveryFor(night(today, minutes: 330, hr: 66, resp: 18, restless: 12), b);
      expect(good.available, isTrue);
      expect(good.score, greaterThan(poor.score));
      expect(poor.reduced, isTrue);
      expect(recoveryFor(night(today), PersonalBaseline.compute(week(count: 3))).available, isFalse);
    });

    test('training load per day and load spikes', () {
      final sessions = [
        TrainingSession(id: 'a', date: today, type: 'Gym', durationMin: 90, intensity: TrainingIntensity.hard),
        TrainingSession(
            id: 'b',
            date: today.subtract(const Duration(days: 14)),
            type: 'Gym',
            durationMin: 30,
            intensity: TrainingIntensity.easy),
      ];
      final link =
          trainingLink(history: week(), sessions: sessions, baseline: PersonalBaseline.compute(week()), now: today);
      expect(link.weekLoad, 180);
      expect(link.loadSpike, isTrue);
    });
  });

  group('shift worker (MR11–MR14)', () {
    test('rota pattern and sleep windows', () {
      final shifts = [
        ShiftEntry(today, ShiftType.night),
        ShiftEntry(today.add(const Duration(days: 1)), ShiftType.day),
      ];
      expect(shiftPattern(shifts, today), 'Rotating');
      expect(shiftPattern([ShiftEntry(today, ShiftType.night)], today), 'Fixed night');
      final w = windowFor(today, ShiftType.night, 7);
      expect(w.sleepStart, const TimeOfDay(hour: 8, minute: 0));
      expect(w.sleepEnd, const TimeOfDay(hour: 15, minute: 0));
    });

    test('day sleep and naps get their own groups and baselines', () {
      final history = [
        night(today, bedHour: 8, minutes: 420), // day sleep after a night shift
        night(today.subtract(const Duration(days: 1)), bedHour: 14, minutes: 90), // nap
        ...week().skip(2),
      ];
      final s = shiftInsight(history: history, shifts: const [], goalHours: 7, now: today);
      expect(s.daySessions, 1);
      expect(s.naps, 1);
      expect(s.baselines.map((b) => b.group), containsAll([ShiftGroup.afterNight, ShiftGroup.nap, ShiftGroup.dayOff]));
      expect(s.lastGroup, ShiftGroup.afterNight);
    });
  });

  group('travel (MR15–MR17)', () {
    test('eastward trip shifts earlier before, then back after return', () {
      final trip = TripPlan(
        destination: 'Tokyo',
        departure: today.add(const Duration(days: 5)),
        returnDate: today.add(const Duration(days: 15)),
        destinationOffsetMin: 540,
        homeOffsetMin: 120, // +7 h
      );
      final plan = jetLagPlan(trip, const TimeOfDay(hour: 23, minute: 0), const TimeOfDay(hour: 7, minute: 0));
      final before = plan.where((d) => d.beforeTrip).toList();
      expect(before.length, 3);
      expect(before.last.bedtime, const TimeOfDay(hour: 20, minute: 0)); // 3 h earlier the day before leaving
      final after = plan.where((d) => !d.beforeTrip).toList();
      expect(after.first.shiftMin, -420);
      expect(after.last.shiftMin, 0);
    });

    test('wraps a 23 h difference to 1 h', () {
      expect(wrappedDifference(23 * 60), -60);
    });
  });

  group('couple, elderly and baby (MR21, MR23–MR29)', () {
    test('wake-ups right after partner movement are linked', () {
      final me = night(today, wakes: [(60, 5)]);
      final partnerNight = night(today, restless: 7); // moving in the first 70 minutes
      final link = partnerDisturbance([me], [partnerNight]);
      expect(link.wakeUps, 1);
      expect(link.afterMovement, 1);
    });

    test('bed exits have durations and notification hours wrap midnight', () {
      final n = night(today, wakes: [(120, 4), (300, 10)], bedExits: 1);
      final exits = bedExitsOf(n);
      expect(exits.length, 1);
      expect(exits.single.minutes, 22); // the longest wake period
      expect(
          inWindow(const TimeOfDay(hour: 2, minute: 0), const TimeOfDay(hour: 22, minute: 0),
              const TimeOfDay(hour: 7, minute: 0)),
          isTrue);
      expect(
          inWindow(const TimeOfDay(hour: 12, minute: 0), const TimeOfDay(hour: 22, minute: 0),
              const TimeOfDay(hour: 7, minute: 0)),
          isFalse);
    });

    test('elderly: long exits inside notification hours are reported', () {
      final history = [
        night(today, wakes: [(240, 10)], bedExits: 1),
        ...week().skip(1)
      ];
      final i = elderlyInsight(
          history: history, baseline: PersonalBaseline.compute(history), plan: const ElderlyPlan(noReturnMin: 15));
      expect(i.longExits.length, 1);
    });

    test('child metrics are age-appropriate only', () {
      final c = childNightOf(night(today, wakes: [(100, 5), (200, 5)], bedExits: 1));
      expect(c.wakings, 2);
      expect(c.bedExits, 1);
    });
  });

  group('programs and persistence', () {
    test('programs survive a JSON round trip', () {
      final p = ModePrograms(
        exams: [ExamEntry(id: '1', title: 'Physics', date: today)],
        training: [
          TrainingSession(id: 't', date: today, type: 'Gym', durationMin: 45, intensity: TrainingIntensity.hard)
        ],
        shifts: [ShiftEntry(today, ShiftType.evening)],
        trip: TripPlan(
            destination: 'Paris',
            departure: today,
            returnDate: today.add(const Duration(days: 3)),
            destinationOffsetMin: 60,
            homeOffsetMin: 120),
        couple: const CouplePlan(partnerName: 'Lina', mySide: BedSide.right, iShare: true),
        elderly: const ElderlyPlan(noReturnMin: 20, notifyFrom: TimeOfDay(hour: 21, minute: 30)),
        baby: const BabyPlan(childName: 'Adam', ownBedConfirmed: true, childTopperConfirmed: true),
      );
      final back = ModePrograms.fromJson(p.toJson().cast<String, dynamic>());
      expect(back.exams.single.title, 'Physics');
      expect(back.training.single.intensity, TrainingIntensity.hard);
      expect(back.shifts.single.type, ShiftType.evening);
      expect(back.trip!.destination, 'Paris');
      expect(back.couple.partnerName, 'Lina');
      expect(back.couple.mySide, BedSide.right);
      expect(back.elderly.noReturnMin, 20);
      expect(back.elderly.notifyFrom, const TimeOfDay(hour: 21, minute: 30));
      expect(back.baby.setupComplete, isTrue);
    });

    test('baby monitoring needs the child bed checklist (MR27)', () {
      expect(const BabyPlan(childName: 'Adam', ownBedConfirmed: true).setupComplete, isFalse);
    });

    test('each account keeps its own personalization; sign-out clears it', () async {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      final auth = c.read(authServiceProvider);

      await auth.register(
          email: 'a@x.com', password: 'Abcdef1!', profile: UserProfile.empty.copyWith(email: 'a@x.com'));
      c.read(scheduleProvider.notifier).state =
          const SleepSchedule(TimeOfDay(hour: 21, minute: 30), TimeOfDay(hour: 5, minute: 30));
      c.read(sleepRoutineProvider.notifier).apply((r) => r.copyWith(windDownLeadMin: 60));
      c.read(alarmOnProvider.notifier).state = false;
      c.read(modeProgramsProvider.notifier).addExam('Physics', today);
      c
          .read(careContactsProvider.notifier)
          .invite('elderly', name: 'Sara', relation: 'Daughter', access: CareAccess.summary);

      auth.logout();
      // Signed out: nothing of A is left on screen.
      expect(c.read(scheduleProvider).bedtime, const TimeOfDay(hour: 23, minute: 0));
      expect(c.read(modeProgramsProvider).exams, isEmpty);
      expect(c.read(careContactsProvider), isEmpty);
      expect(c.read(alarmOnProvider), isTrue);

      await auth.register(
          email: 'b@x.com', password: 'Abcdef1!', profile: UserProfile.empty.copyWith(email: 'b@x.com'));
      expect(c.read(modeProgramsProvider).exams, isEmpty); // B never sees A's data
      c.read(modeProgramsProvider.notifier).addExam('History', today);
      auth.logout();

      await auth.login('a@x.com', 'Abcdef1!');
      expect(c.read(scheduleProvider).bedtime, const TimeOfDay(hour: 21, minute: 30));
      expect(c.read(sleepRoutineProvider).windDownLeadMin, 60);
      expect(c.read(alarmOnProvider), isFalse);
      expect(c.read(modeProgramsProvider).exams.single.title, 'Physics');
      expect(c.read(careContactsProvider)['elderly']!.single.name, 'Sara');
    });

    test('mode stats and recommendations differ between modes (SR18)', () {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      expect(c.read(modeStatsProvider('athlete')).first.label, 'Recovery (est.)');
      expect(c.read(modeStatsProvider('elderly')).first.label, 'Bed exits');
      expect(c.read(modeRecommendationsProvider('shift')).first.title, 'Add your shifts');
    });
  });
}
