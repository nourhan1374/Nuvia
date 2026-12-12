import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nuvia/core/api/providers.dart';
import 'package:nuvia/core/models/sleep_night.dart';
import 'package:nuvia/core/models/user_profile.dart';
import 'package:nuvia/features/personalization/hub/mode_content.dart';
import 'package:nuvia/features/personalization/logic/mode_insights.dart';
import 'package:nuvia/features/personalization/state/mode_insight_providers.dart';
import 'package:nuvia/features/personalization/state/mode_programs.dart';
import 'package:nuvia/features/personalization/state/personalization_models.dart';
import 'package:nuvia/features/personalization/state/personalization_providers.dart';
import 'package:nuvia/features/user_management/auth_service.dart';

final today = DateTime(2026, 12, 7);
final noon = DateTime(2026, 12, 7, 12);

SleepNight night(DateTime morning,
    {int minutes = 480, int bedHour = 23, int bedExits = 0, double hr = 58, int restless = 2}) {
  final bedtime = DateTime(morning.year, morning.month, morning.day - (bedHour >= 12 ? 1 : 0), bedHour);
  final points = (minutes / 10).ceil();
  return SleepNight(
    date: DateTime(morning.year, morning.month, morning.day),
    score: 80,
    timeInBedMin: minutes,
    bedtime: bedtime,
    stages: [StageSegment(SleepStage.light, 0, minutes.toDouble())],
    heartRate: List.filled(points, hr),
    respiration: List.filled(points, 15),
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

List<SleepNight> nights(int count, {int skip = -1}) => [
      for (var i = 0; i < count; i++)
        if (i != skip) night(today.subtract(Duration(days: i))),
    ];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('event-based mode suggestions', () {
    test('an exam suggests Student mode with a reason; dismissing hides it for good', () {
      final p = ModePrograms(exams: [ExamEntry(id: 'e1', title: 'Physics', date: today.add(const Duration(days: 5)))]);
      final s = eventModeSuggestion(activeModeId: 'athlete', programs: p, now: noon);
      expect(s!.modeId, 'student');
      expect(s.reason, contains('Physics'));
      expect(eventModeSuggestion(activeModeId: 'student', programs: p, now: noon), isNull);
      final dismissed = p.copyWith(dismissedSuggestions: {s.key});
      expect(eventModeSuggestion(activeModeId: 'athlete', programs: dismissed, now: noon), isNull);
      // A new exam is a new suggestion.
      final more = dismissed.copyWith(
          exams: [...dismissed.exams, ExamEntry(id: 'e2', title: 'Maths', date: today.add(const Duration(days: 2)))]);
      expect(eventModeSuggestion(activeModeId: 'athlete', programs: more, now: noon)!.key, 'student:e2');
    });

    test('a trip comes first, a rota with night work suggests Shift Worker, doctors get none', () {
      final trip = TripPlan(
          destination: 'Tokyo',
          departure: today.add(const Duration(days: 3)),
          returnDate: today.add(const Duration(days: 9)),
          destinationOffsetMin: 540,
          homeOffsetMin: 120);
      final p = ModePrograms(
        trip: trip,
        exams: [ExamEntry(id: 'e1', title: 'Physics', date: today.add(const Duration(days: 5)))],
        shifts: [ShiftEntry(today, ShiftType.night), ShiftEntry(today.add(const Duration(days: 1)), ShiftType.night)],
      );
      expect(eventModeSuggestion(activeModeId: 'athlete', programs: p, now: noon)!.modeId, 'travel');
      expect(eventModeSuggestion(activeModeId: 'doctor', programs: p, now: noon), isNull);
      final rota = ModePrograms(shifts: p.shifts);
      expect(eventModeSuggestion(activeModeId: 'athlete', programs: rota, now: noon)!.modeId, 'shift');
      // Two ordinary day shifts are not a reason to suggest Shift Worker.
      final dayJob = ModePrograms(
          shifts: [ShiftEntry(today, ShiftType.day), ShiftEntry(today.add(const Duration(days: 1)), ShiftType.day)]);
      expect(eventModeSuggestion(activeModeId: 'athlete', programs: dayJob, now: noon), isNull);
    });

    test('accepting switches only through the controller; dismissal is saved per account', () async {
      final c = ProviderContainer(overrides: [clockProvider.overrideWithValue(() => noon)]);
      addTearDown(c.dispose);
      final auth = c.read(authServiceProvider);
      await auth.register(
          email: 's@x.com', password: 'Abcdef1!', profile: UserProfile.empty.copyWith(email: 's@x.com'));
      expect(auth.setMode('athlete'), isTrue); // picked at sign-up
      c.read(modeProgramsProvider.notifier).addExam('Physics', today.add(const Duration(days: 4)));
      final s = c.read(eventSuggestionProvider)!;
      expect(c.read(activeModeIdProvider), 'athlete'); // never switched on its own
      final student = modeById(c.read(modesProvider), s.modeId);
      expect(c.read(personalizationControllerProvider).switchTo(student), isTrue);
      expect(c.read(activeModeIdProvider), 'student');
      expect(c.read(eventSuggestionProvider), isNull);

      c.read(personalizationControllerProvider).switchTo(modeById(c.read(modesProvider), 'athlete'));
      c.read(modeProgramsProvider.notifier).dismissSuggestion(s.key);
      expect(c.read(eventSuggestionProvider), isNull);
      auth.logout();
      await auth.login('s@x.com', 'Abcdef1!');
      expect(c.read(modeProgramsProvider).dismissedSuggestions, contains(s.key));
      expect(c.read(eventSuggestionProvider), isNull);
    });
  });

  group('weekly charts', () {
    test('recovery: 7 days ending today, a missing night stays empty', () {
      final history = nights(20, skip: 2);
      final week = weeklyRecovery(history, PersonalBaseline.compute(history), noon);
      expect(week.length, 7);
      expect(week.last.day, today);
      expect(week[4].value, isNull); // 2 days ago
      expect(week[4].note, 'No night recorded');
      expect(week.where((d) => d.value != null).length, 6);
    });

    test('recovery waits for the baseline', () {
      final history = nights(3);
      expect(weeklyRecovery(history, PersonalBaseline.compute(history), noon).every((d) => d.value == null), isTrue);
    });

    test('adjustment: away and before-return days have no value, after return a percentage', () {
      final history = nights(20);
      final trip = TripPlan(
          destination: 'Paris',
          departure: today.subtract(const Duration(days: 6)),
          returnDate: today.subtract(const Duration(days: 3)),
          destinationOffsetMin: 60,
          homeOffsetMin: 120);
      final baseline = PersonalBaseline.compute(baselineNights(history, trip: trip));
      final week = weeklyAdjustment(history, trip, baseline, noon);
      expect(week[1].note, 'Away'); // 5 days ago
      expect(week[3].note, 'Away'); // the return morning
      expect(week.sublist(4).every((d) => d.value != null && d.value! >= 0 && d.value! <= 100), isTrue);
      expect(weeklyAdjustment(history, null, baseline, noon).every((d) => d.value == null), isTrue);
    });

    test('bed exits per night', () {
      final history = [night(today, bedExits: 3), night(today.subtract(const Duration(days: 1)), bedExits: 1)];
      final week = weeklyBedExits(history, noon);
      expect(week.last.value, 3);
      expect(week[5].value, 1);
      expect(week.first.value, isNull);
    });
  });

  group('shift sleep-label corrections', () {
    test('a correction moves the session to another baseline without duplicating it', () {
      final history = [night(today, bedHour: 8, minutes: 420), ...nights(10).skip(1)];
      final before = shiftInsight(history: history, shifts: const [], goalHours: 7, now: noon);
      expect(before.daySessions, 1);
      expect(before.lastGroup, ShiftGroup.afterNight);

      final labels = {sleepKey(history.first.bedtime): 'nap'};
      final after = shiftInsight(history: history, shifts: const [], goalHours: 7, now: noon, labels: labels);
      expect(after.daySessions, 0);
      expect(after.naps, 1);
      expect(after.lastGroup, ShiftGroup.nap);
      final total = after.baselines.fold<int>(0, (a, b) => a + b.nights);
      expect(total, history.length); // same sessions, no copies
    });

    test('choosing the detected label again removes the correction; corrections persist', () async {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      final n = c.read(historyProvider).first;
      final ctrl = c.read(modeProgramsProvider.notifier);
      ctrl.setSleepLabel(n.bedtime, 'day');
      expect(c.read(recentSessionsProvider).first.$2, SleepContext.day);
      expect(c.read(recentSessionsProvider).first.$3, isTrue);
      ctrl.setSleepLabel(n.bedtime, null);
      expect(c.read(modeProgramsProvider).sleepLabels, isEmpty);
      final json = ModePrograms(sleepLabels: {sleepKey(n.bedtime): 'nap'}).toJson();
      expect(ModePrograms.fromJson(json.cast<String, dynamic>()).sleepLabels.values.single, 'nap');
    });
  });

  group('recovery-based training planner', () {
    const noLink =
        TrainingLink(pairs: 0, recoveryAfterHard: null, recoveryAfterLight: null, weekLoad: 0, usualWeekLoad: 0);
    List<PlanDay> plan(RecoveryEstimate r,
            {TrainingLink link = noLink,
            List<TrainingSession> sessions = const [],
            Map<String, String> planned = const {}}) =>
        trainingPlan(recovery: r, link: link, sessions: sessions, planned: planned, now: noon);

    test('no estimate yet → at most moderate, with the reason', () {
      final p = plan(const RecoveryEstimate(available: false, nightsToGo: 3));
      expect(p.first.suggested, TrainingLevel.moderate);
      expect(p.first.why, contains('3 more nights'));
    });

    test('reduced → rest today, easy tomorrow; good → hard', () {
      final reduced = plan(const RecoveryEstimate(available: true, score: 40));
      expect(reduced[0].suggested, TrainingLevel.rest);
      expect(reduced[1].suggested, TrainingLevel.easy);
      expect(plan(const RecoveryEstimate(available: true, score: 65)).first.suggested, TrainingLevel.moderate);
      final good = plan(const RecoveryEstimate(available: true, score: 85));
      expect(good[0].suggested, TrainingLevel.hard);
      expect(good[1].suggested, TrainingLevel.easy); // never two hard days in a row
    });

    test('a hard session yesterday or a load jump holds today back', () {
      final yesterday = [
        TrainingSession(
            id: 'y',
            date: today.subtract(const Duration(days: 1)),
            type: 'Gym',
            durationMin: 60,
            intensity: TrainingIntensity.hard),
      ];
      expect(plan(const RecoveryEstimate(available: true, score: 85), sessions: yesterday).first.suggested,
          TrainingLevel.easy);
      const spike =
          TrainingLink(pairs: 0, recoveryAfterHard: null, recoveryAfterLight: null, weekLoad: 400, usualWeekLoad: 100);
      expect(plan(const RecoveryEstimate(available: true, score: 85), link: spike).first.suggested,
          TrainingLevel.moderate);
    });

    test('the user can plan above the suggestion, and it is flagged', () {
      final p = plan(const RecoveryEstimate(available: true, score: 40), planned: {dayKey(today): 'hard'});
      expect(p.first.chosen, TrainingLevel.hard);
      expect(p.first.aboveSuggestion, isTrue);
    });

    test('the provider follows the live recovery estimate', () {
      final c = ProviderContainer(overrides: [clockProvider.overrideWithValue(() => noon)]);
      addTearDown(c.dispose);
      final r = c.read(recoveryProvider);
      final p = c.read(trainingPlanProvider);
      expect(p.length, 3);
      if (r.available && r.score < 55) expect(p.first.suggested, TrainingLevel.rest);
      c.read(modeProgramsProvider.notifier).planTraining(DateTime.now(), 'easy');
      expect(c.read(modeProgramsProvider).plannedTraining.values.single, 'easy');
    });
  });

  group('content and caretaker', () {
    test('Baby & Parent has the two new original bedtime stories, fully written', () {
      final stories = ModeContent.of('baby').sections.firstWhere((s) => s.kind == 'stories').items;
      expect(stories.length, 7);
      final titles = stories.map((s) => s.title).toList();
      expect(titles, containsAll(["Sleepy Snail's Slow Goodnight", 'Noor and the Night Garden']));
      expect(titles.toSet().length, titles.length);
      for (final t in ["Sleepy Snail's Slow Goodnight", 'Noor and the Night Garden']) {
        final s = stories.firstWhere((x) => x.title == t);
        expect(s.isStory, isTrue);
        expect(s.paragraphs.length, greaterThanOrEqualTo(4));
        expect(s.ages, isNotEmpty);
        expect(s.tag, 'Story');
      }
    });

    test('Caretaker lists everyone who shares; "Critical alerts only" changes what counts, not who is shown', () {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      final n = c.read(careContactsProvider.notifier);
      final a = n.invite('caretaker', name: 'Mom', relation: 'Mother', access: CareAccess.summary);
      expect(c.read(caretakerOverviewProvider), isEmpty); // pending: not shared yet
      n.simulateAccept('caretaker', a.id);
      final people = c.read(caretakerOverviewProvider);
      expect(people.single.contact.name, 'Mom');
      expect(people.single.shownAlerts(criticalOnly: true),
          lessThanOrEqualTo(people.single.shownAlerts(criticalOnly: false)));
    });
  });
}
