import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nuvia/core/api/mock_repository.dart';
import 'package:nuvia/core/api/providers.dart';
import 'package:nuvia/core/models/sleep_night.dart';
import 'package:nuvia/features/personalization/logic/mode_insights.dart';
import 'package:nuvia/features/personalization/state/mode_insight_providers.dart';
import 'package:nuvia/features/personalization/state/mode_programs.dart';
import 'package:nuvia/features/personalization/state/personalization_providers.dart';
import 'package:nuvia/features/personalization/widgets/programs/athlete_panel.dart';
import 'package:nuvia/features/personalization/widgets/programs/program_common.dart';

// Athlete mode: recovery, planner, training & recovery chart and the
// training log, with a fixed "now" (Saturday 12 December 2026, noon) and
// sleep history built around it.

final now = DateTime(2026, 12, 12, 12);
final today = DateTime(2026, 12, 12);
DateTime day(int offset) => DateTime(2026, 12, 12 + offset);

SleepNight night(DateTime morning, {int minutes = 480, double hr = 56, double resp = 15, int restless = 2}) {
  final points = (minutes / 10).ceil();
  return SleepNight(
    date: DateTime(morning.year, morning.month, morning.day),
    score: 80,
    timeInBedMin: minutes,
    bedtime: DateTime(morning.year, morning.month, morning.day - 1, 23),
    stages: [StageSegment(SleepStage.light, 0, minutes.toDouble())],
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
    bedExits: 0,
    avgLoadKg: 60,
  );
}

/// 20 nights, newest first; they vary a little so the baseline has a spread,
/// and last night was a good one.
final history = [
  night(today, minutes: 540, hr: 53, restless: 0),
  for (var i = 1; i < 20; i++)
    night(day(-i), minutes: 450 + (i % 4) * 15, hr: 55 + (i % 3).toDouble(), restless: 1 + i % 4),
];

ProviderContainer container() {
  final c = ProviderContainer(overrides: [
    clockProvider.overrideWithValue(() => now),
    historyProvider.overrideWithValue(history),
  ]);
  addTearDown(c.dispose);
  return c;
}

Future<ProviderContainer> pumpPanel(WidgetTester tester, {Size size = const Size(390, 844)}) async {
  tester.view.physicalSize = size * 3;
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  final c = container();
  final athlete = MockRepository.modes.firstWhere((m) => m.id == 'athlete');
  await tester.pumpWidget(UncontrolledProviderScope(
    container: c,
    child: MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(padding: const EdgeInsets.all(20), child: AthletePanel(mode: athlete)),
      ),
    ),
  ));
  await tester.pumpAndSettle();
  return c;
}

Future<void> tapIt(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.tap(f);
  await tester.pumpAndSettle();
}

Future<void> tapKey(WidgetTester tester, String key) => tapIt(tester, find.byKey(ValueKey(key)));

/// Lets snack bars and delayed clean-ups finish, so no timer is left pending.
Future<void> flushTimers(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 6));
  await tester.pumpAndSettle();
}

Finder chip(String text) =>
    find.descendant(of: find.byType(ChoiceChips<TrainingLevel>), matching: find.textContaining(text));

String textOf(WidgetTester tester, String key) => tester.widget<Text>(find.byKey(ValueKey(key))).data!;

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  group('Athlete data and logic', () {
    test('log, edit, remove and undo keep the log newest first', () {
      final c = container();
      final n = c.read(modeProgramsProvider.notifier);
      n.logTraining(date: day(-3), type: 'Gym', minutes: 60, intensity: TrainingIntensity.hard);
      n.logTraining(date: day(-1), type: 'Running', minutes: 30, intensity: TrainingIntensity.easy);
      expect(c.read(modeProgramsProvider).training.map((t) => t.type), ['Running', 'Gym']);
      final gym = c.read(modeProgramsProvider).training.last;
      n.updateTraining(gym.id, date: today, type: 'Swimming', minutes: 45, intensity: TrainingIntensity.moderate);
      final first = c.read(modeProgramsProvider).training.first;
      expect((first.id, first.type, first.date, first.durationMin, first.load), (gym.id, 'Swimming', today, 45, 67.5));
      n.removeTraining(gym.id);
      expect(c.read(modeProgramsProvider).training.length, 1);
      n.restoreTraining(first);
      expect(c.read(modeProgramsProvider).training.map((t) => t.id).first, gym.id);
    });

    test('sample sessions are marked, saved as samples and removed together', () {
      final c = container();
      final n = c.read(modeProgramsProvider.notifier);
      n.logTraining(date: today, type: 'Gym', minutes: 60, intensity: TrainingIntensity.hard);
      n.addSampleWeeks(now);
      final all = c.read(modeProgramsProvider).training;
      expect(all.where((t) => t.demo).length, 9);
      expect(all.where((t) => !t.demo).single.type, 'Gym');
      expect(all.every((t) => !t.date.isAfter(today)), isTrue);
      final back = ModePrograms.fromJson(c.read(modeProgramsProvider).toJson());
      expect(back.training.where((t) => t.demo).length, 9);
      n.removeSamples();
      expect(c.read(modeProgramsProvider).training.single.type, 'Gym');
    });

    test('load per day and the recovery of the night after it', () {
      final c = container();
      final n = c.read(modeProgramsProvider.notifier);
      n.logTraining(date: day(-1), type: 'Gym', minutes: 60, intensity: TrainingIntensity.hard);
      n.logTraining(date: day(-1), type: 'Running', minutes: 30, intensity: TrainingIntensity.easy);
      final week = c.read(loadRecoveryProvider(7));
      expect(week.length, 7);
      expect(week.first.day, day(-6));
      expect(week.last.day, today);
      final yesterday = week[5];
      expect((yesterday.load, yesterday.sessions, yesterday.top), (150.0, 2, TrainingIntensity.hard));
      // The night after yesterday is last night, the one the recovery card shows.
      expect(yesterday.recoveryNext, c.read(recoveryProvider).score.toDouble());
      expect(week.last.recoveryNext, isNull); // tonight hasn't happened yet
      expect(c.read(loadRecoveryProvider(14)).length, 14);
    });

    test('load ratio against a usual week', () {
      const link = TrainingLink(
          pairs: 0, recoveryAfterHard: null, recoveryAfterLight: null, weekLoad: 260, usualWeekLoad: 200);
      expect(link.loadRatio, 1.3);
      expect(const TrainingLink(
              pairs: 0, recoveryAfterHard: null, recoveryAfterLight: null, weekLoad: 50, usualWeekLoad: 0)
          .loadRatio, isNull);
    });
  });

  group('Athlete panel (widgets)', () {
    testWidgets('recovery ring shows the live estimate and the change', (tester) async {
      final c = await pumpPanel(tester);
      final r = c.read(recoveryProvider);
      expect(r.available, isTrue);
      expect(textOf(tester, 'recovery-score'), '${r.score}');
      expect(find.textContaining('the night before'), findsOneWidget);
      expect(find.text('Sleep duration'), findsOneWidget);
      expect(find.text('Demo nights'), findsWidgets);
    });

    testWidgets('planner: pick a day, change its level, go back to the suggestion', (tester) async {
      final c = await pumpPanel(tester);
      final plan = c.read(trainingPlanProvider);
      expect(textOf(tester, 'plan-why'), plan[0].why);
      await tapKey(tester, 'plan-day-1');
      expect(textOf(tester, 'plan-why'), plan[1].why);
      final other = TrainingLevel.values.firstWhere((l) => l != plan[1].suggested && l != TrainingLevel.rest);
      await tapIt(tester, chip(other.label).first);
      expect(c.read(modeProgramsProvider).plannedTraining[dayKey(day(1))], other.name);
      expect(find.bySemanticsLabel('Tomorrow: ${other.label}, your plan'), findsOneWidget);
      await tapIt(tester, chip(plan[1].suggested.label).first);
      expect(c.read(modeProgramsProvider).plannedTraining.containsKey(dayKey(day(1))), isFalse);
      expect(tester.takeException(), isNull);
    });

    testWidgets('logging, editing and removing a session updates the table, chart and load', (tester) async {
      final c = await pumpPanel(tester);
      expect(find.text('No sessions yet.'), findsOneWidget);
      expect(textOf(tester, 'week-load'), '0');

      // Log: Gym, 60 min (default), hard.
      await tapIt(tester, find.text('Log'));
      await tapIt(tester, find.descendant(of: find.byType(ChoiceChips<String>), matching: find.text('Gym')));
      await tapIt(tester, find.text('Hard').last);
      expect(textOf(tester, 'session-load'), 'Load: 120 (hard day)');
      await tapKey(tester, 'session-save');
      final s = c.read(modeProgramsProvider).training.single;
      expect((s.type, s.durationMin, s.intensity, s.date), ('Gym', 60, TrainingIntensity.hard, today));
      expect(find.byKey(ValueKey('session-${s.id}')), findsOneWidget);
      expect(textOf(tester, 'week-load'), '120');
      expect(find.textContaining('1 session · load 120'), findsOneWidget); // today is picked in the chart

      // Edit: make it easy.
      await tapKey(tester, 'session-${s.id}');
      expect(find.text('Edit session'), findsOneWidget);
      await tapIt(tester, find.text('Easy').last);
      await tapKey(tester, 'session-save');
      expect(c.read(modeProgramsProvider).training.single.intensity, TrainingIntensity.easy);
      expect(textOf(tester, 'week-load'), '60');

      // Remove, then undo.
      await tapKey(tester, 'session-${s.id}');
      await tapKey(tester, 'session-delete');
      expect(c.read(modeProgramsProvider).training, isEmpty);
      expect(find.text('No sessions yet.'), findsOneWidget);
      await tapIt(tester, find.text('Undo'));
      expect(c.read(modeProgramsProvider).training.single.id, s.id);
      await flushTimers(tester);
      expect(tester.takeException(), isNull);
    });

    testWidgets('sample sessions fill the chart and log, and can be removed', (tester) async {
      final c = await pumpPanel(tester);
      await tapKey(tester, 'add-samples');
      expect(c.read(modeProgramsProvider).training.length, 9);
      expect(find.textContaining('(sample)'), findsNWidgets(5));
      await tapKey(tester, 'log-show-all');
      expect(find.textContaining('(sample)'), findsNWidgets(9));

      // The chart: switch to 14 days and pick a day with training.
      await tapIt(tester, find.text('14 days'));
      expect(find.byKey(const ValueKey('load-day-13')), findsOneWidget);
      await tapKey(tester, 'load-day-11'); // 2 days ago: Gym 60 min hard
      expect(find.textContaining('Thu 10 Dec: 1 session · load 120'), findsOneWidget);

      await flushTimers(tester); // let the "samples added" snack bar go, as a user would
      await tapKey(tester, 'remove-samples');
      expect(c.read(modeProgramsProvider).training, isEmpty);
      expect(find.text('No sessions yet.'), findsOneWidget);
      await flushTimers(tester);
      expect(tester.takeException(), isNull);
    });

    testWidgets("the planner's log button opens the sheet at today's level", (tester) async {
      final c = await pumpPanel(tester);
      final today0 = c.read(trainingPlanProvider).first;
      final level = today0.chosen ?? today0.suggested;
      await tapKey(tester, 'plan-log-today');
      if (level == TrainingLevel.rest) {
        expect(find.textContaining('Rest day'), findsOneWidget);
      } else {
        expect(find.text('Log training'), findsOneWidget);
        await tapKey(tester, 'session-save');
        expect(c.read(modeProgramsProvider).training.single.intensity.name, level.name);
      }
      await flushTimers(tester);
      expect(tester.takeException(), isNull);
    });

    for (final (name, size) in [
      ('smallest phone (320 × 568)', const Size(320, 568)),
      ('small Android phone (360 × 640)', const Size(360, 640)),
      ('tablet (800 × 1280)', const Size(800, 1280)),
    ]) {
      testWidgets('no overflow on a $name, with data', (tester) async {
        final c = await pumpPanel(tester, size: size);
        c.read(modeProgramsProvider.notifier)
          ..addSampleWeeks(now)
          ..logTraining(date: today, type: 'Other', minutes: 240, intensity: TrainingIntensity.hard);
        await tester.pumpAndSettle();
        await tapKey(tester, 'plan-day-2');
        await tapIt(tester, find.text('14 days'));
        await tapKey(tester, 'log-show-all');
        expect(tester.takeException(), isNull);
      });
    }
  });
}
