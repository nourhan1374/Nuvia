import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nuvia/core/api/mock_repository.dart';
import 'package:nuvia/core/api/providers.dart';
import 'package:nuvia/core/models/guardian.dart';
import 'package:nuvia/core/models/sleep_night.dart';
import 'package:nuvia/features/personalization/hub/content/basics_content.dart';
import 'package:nuvia/features/personalization/hub/mode_content.dart';
import 'package:nuvia/features/personalization/hub/mode_hub_screen.dart';
import 'package:nuvia/features/personalization/hub/widgets/hub_tips.dart';
import 'package:nuvia/features/personalization/logic/mode_insights.dart';
import 'package:nuvia/features/personalization/modes_screen.dart';
import 'package:nuvia/features/personalization/state/mode_insight_providers.dart';
import 'package:nuvia/features/personalization/state/mode_programs.dart';
import 'package:nuvia/features/personalization/state/personalization_providers.dart';
import 'package:nuvia/features/personalization/widgets/programs/student_panel.dart';

// Phase 1 (Standard mode removed) and Phase 2 (Student exam calendar, caffeine
// and water log, compact tips). Widget tests use a fixed "now":
// Saturday 12 December 2026, noon.

final now = DateTime(2026, 12, 12, 12);
final today = DateTime(2026, 12, 12);
DateTime day(int offset) => DateTime(2026, 12, 12 + offset);

SleepNight night(DateTime morning, {int score = 80}) => SleepNight(
      date: DateTime(morning.year, morning.month, morning.day),
      score: score,
      timeInBedMin: 480,
      bedtime: DateTime(morning.year, morning.month, morning.day - 1, 23),
      stages: const [StageSegment(SleepStage.light, 0, 480)],
      heartRate: const [58],
      respiration: const [15],
      movement: const [0.1],
      soundDb: const [34],
      temperature: const [22],
      humidity: const [45],
      tvoc: const [120],
      eco2: const [600],
      snoreEvents: 0,
      coughEvents: 0,
      bedExits: 0,
      avgLoadKg: 60,
    );

Future<ProviderContainer> pumpPanel(WidgetTester tester, {Size size = const Size(390, 844)}) async {
  tester.view.physicalSize = size * 3;
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  final c = ProviderContainer(overrides: [clockProvider.overrideWithValue(() => now)]);
  addTearDown(c.dispose);
  final student = MockRepository.modes.firstWhere((m) => m.id == 'student');
  await tester.pumpWidget(UncontrolledProviderScope(
    container: c,
    child: MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: StudentPanel(mode: student),
        ),
      ),
    ),
  ));
  await tester.pumpAndSettle();
  return c;
}

/// Pumps a few frames: the mode spaces have looping header animations, so
/// they never "settle".
Future<void> frames(WidgetTester tester, [int n = 12]) async {
  for (var i = 0; i < n; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

String? selectedDay(WidgetTester tester) => tester.widget<Text>(find.byKey(const ValueKey('cal-selected-day'))).data;

/// Lets snack bars and delayed clean-ups finish, so no timer is left pending.
Future<void> flushTimers(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 6));
  await tester.pumpAndSettle();
}

Future<void> tapKey(WidgetTester tester, String key) async {
  final f = find.byKey(ValueKey(key));
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.tap(f);
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  group('Phase 1: Standard mode removed', () {
    test('Standard is gone from every mode list; the remaining modes are unchanged', () {
      final ids = MockRepository.modes.map((m) => m.id).toList();
      expect(ids, isNot(contains('standard')));
      expect(ids, ['student', 'athlete', 'shift', 'travel', 'couple', 'elderly', 'baby', 'caretaker', 'doctor']);
      expect(ModeContent.of('standard'), same(ModeContent.of('student'))); // old links still open a space
    });

    test('a saved "standard" mode falls back to the default; real modes are kept', () {
      expect(kDefaultModeId, 'student');
      expect(knownModeId('standard'), kDefaultModeId);
      expect(knownModeId(null), kDefaultModeId);
      expect(knownModeId('athlete'), 'athlete');
      expect(knownModeId('doctor'), 'doctor');
    });

    test('before sign-in the app is in a real mode, and an unknown id cannot crash it', () {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      expect(c.read(activeModeProvider).id, kDefaultModeId);
      c.read(activeModeIdProvider.notifier).state = 'standard';
      expect(c.read(activeModeProvider).id, kDefaultModeId);
    });

    test('sleep balance (from Standard) follows the active goal in any mode', () {
      final nights = [for (var i = 0; i < 7; i++) night(day(-i))]; // 8 h each
      final c = ProviderContainer(overrides: [historyProvider.overrideWithValue(nights)]);
      addTearDown(c.dispose);
      c.read(sleepGoalProvider.notifier).state = 8;
      expect(c.read(sleepBalanceProvider).debtMin, 0);
      c.read(sleepGoalProvider.notifier).state = 9;
      expect(c.read(sleepBalanceProvider).debtMin, 7 * 60);
      expect(c.read(sleepBalanceProvider).nights, 7);
    });
  });

  group('Student data', () {
    test('exams: add, edit and remove keep the list in date order', () {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      final n = c.read(modeProgramsProvider.notifier);
      n.addExam('Physics', day(10));
      n.addExam('Maths', day(3));
      expect(c.read(modeProgramsProvider).exams.map((e) => e.title), ['Maths', 'Physics']);
      final physics = c.read(modeProgramsProvider).exams.last;
      n.updateExam(physics.id, title: ' Chemistry ', date: day(1), deadline: true);
      final first = c.read(modeProgramsProvider).exams.first;
      expect((first.title, first.date, first.isDeadline), ('Chemistry', day(1), true));
      expect(first.id, physics.id);
      n.removeExam(first.id);
      expect(c.read(modeProgramsProvider).exams.map((e) => e.title), ['Maths']);
    });

    test('several exams on one day are grouped; the month grid starts on Monday', () {
      final exams = [
        ExamEntry(id: 'a', title: 'A', date: day(2)),
        ExamEntry(id: 'b', title: 'B', date: day(0)),
        ExamEntry(id: 'c', title: 'C', date: day(2), isDeadline: true),
      ];
      final g = examsByDay(exams);
      expect(g.keys.toList(), [day(0), day(2)]);
      expect(g[day(2)]!.map((e) => e.id), ['a', 'c']);

      final dec = monthGrid(DateTime(2026, 12)); // 1 Dec 2026 is a Tuesday
      expect(dec.first, isNull);
      expect(dec[1], DateTime(2026, 12, 1));
      expect(dec.length % 7, 0);
      expect(dec.whereType<DateTime>().length, 31);
      final feb = monthGrid(DateTime(2027, 2)); // 1 Feb 2027 is a Monday, 28 days
      expect(feb.first, DateTime(2027, 2, 1));
      expect(feb.length, 28);
    });

    test('intake: one entry per day, +/− never below zero, clearing removes the day', () {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      final n = c.read(modeProgramsProvider.notifier);
      n.adjustIntake(today, caffeine: 1);
      n.adjustIntake(today, caffeine: 1, water: 2);
      n.adjustIntake(today, water: -5);
      expect(c.read(modeProgramsProvider).intake.single.caffeineCups, 2);
      expect(c.read(modeProgramsProvider).intake.single.waterGlasses, 0);
      n.setIntake(day(-3), caffeineCups: 1, waterGlasses: 6);
      expect(c.read(modeProgramsProvider).intake.map((d) => d.date), [today, day(-3)]); // newest first
      n.clearIntake(today);
      expect(c.read(modeProgramsProvider).intake.map((d) => d.date), [day(-3)]);
      n.setIntake(day(-3), caffeineCups: 0, waterGlasses: 0);
      expect(c.read(modeProgramsProvider).intake, isEmpty);
    });

    test('intake table rows: today first, missing days are empty rows', () {
      final rows = intakeRows([IntakeDay(date: day(-2), caffeineCups: 3, waterGlasses: 5)], now);
      expect(rows.length, 7);
      expect(rows.first.date, today);
      expect(rows.first.entry, isNull);
      expect(rows[2].entry!.caffeineCups, 3);
      expect(rows.last.date, day(-6));
      expect(intakeRows(const [], now, days: 14).length, 14);
    });

    test('exams and intake are saved with the account (and old saves still load)', () {
      final p = ModePrograms(
        exams: [ExamEntry(id: 'x', title: 'Physics', date: day(4), isDeadline: true)],
        intake: [IntakeDay(date: day(-1), caffeineCups: 2, waterGlasses: 7)],
      );
      final back = ModePrograms.fromJson(p.toJson());
      expect(back.exams.single.title, 'Physics');
      expect(back.exams.single.isDeadline, isTrue);
      expect(back.intake.single.caffeineCups, 2);
      expect(back.intake.single.waterGlasses, 7);
      expect(ModePrograms.fromJson(const {'exams': []}).intake, isEmpty);
      final dup = ModePrograms.fromJson({
        'intake': [
          {'date': '2026-12-10', 'caffeine': 1, 'water': 1},
          {'date': '2026-12-10', 'caffeine': 4, 'water': 2},
          {'date': 'bad'},
        ]
      });
      expect(dup.intake.single.caffeineCups, 4);
    });

    test('caffeine logged in Student mode feeds the caffeine-vs-sleep comparison', () {
      // Nights after 3+ cups score 60, others 85.
      final cups = {for (var i = 1; i <= 6; i++) day(-i): i.isEven ? 3 : 0};
      final history = [
        for (var i = 0; i < 6; i++) night(day(-i), score: (cups[day(-i - 1)] ?? 0) >= 2 ? 60 : 85),
      ];
      final s = studentInsight(
        history: history,
        exams: const [],
        journal: const [],
        now: now,
        intake: [for (final e in cups.entries) IntakeDay(date: e.key, caffeineCups: e.value, waterGlasses: 4)],
      );
      final caffeine = s.links.singleWhere((l) => l.habit.contains('caffeinated'));
      expect(caffeine.difference, closeTo(-25, 0.01));
      expect(s.links.where((l) => l.habit.contains('screens')), isEmpty); // no screen data logged
      // The intake log wins over the diary for the same day.
      final s2 = studentInsight(
        history: history,
        exams: const [],
        journal: [
          for (final e in cups.entries)
            JournalEntry(date: e.key, caffeineCups: 0, exerciseMin: 0, stress: 1, screenMin: 0),
        ],
        now: now,
        intake: [for (final e in cups.entries) IntakeDay(date: e.key, caffeineCups: e.value)],
      );
      expect(s2.links.singleWhere((l) => l.habit.contains('caffeinated')).difference, closeTo(-25, 0.01));
    });
  });

  group('Student panel (widgets)', () {
    testWidgets('the calendar follows adding, editing and removing an exam', (tester) async {
      final c = await pumpPanel(tester);
      expect(find.text('December 2026'), findsOneWidget);
      expect(selectedDay(tester), 'Today · Sat 12 Dec');
      expect(find.text('Nothing planned for this day.'), findsOneWidget);

      // Add on a chosen day: tap the 19th, then "Add here".
      await tapKey(tester, 'cal-day-2026-12-19');
      expect(selectedDay(tester), 'Sat 19 Dec');
      await tapKey(tester, 'cal-add-on-day');
      await tester.enterText(find.byType(TextField).last, 'Physics');
      await tapKey(tester, 'exam-save');
      expect(c.read(modeProgramsProvider).exams.single.date, day(7));
      expect(find.text('Physics'), findsNWidgets(2)); // the day's list + "coming up"
      expect(find.text('In 7 days'), findsOneWidget);
      expect(find.bySemanticsLabel('Sat 19 Dec, 1 planned'), findsOneWidget);

      // Edit: rename and turn it into a deadline.
      final id = c.read(modeProgramsProvider).exams.single.id;
      await tapKey(tester, 'exam-$id');
      await tester.enterText(find.byType(TextField).last, 'Lab report');
      await tester.tap(find.text('Deadline').last);
      await tester.pumpAndSettle();
      await tapKey(tester, 'exam-save');
      expect(find.text('Physics'), findsNothing);
      expect(find.text('Lab report'), findsNWidgets(2));
      expect(c.read(modeProgramsProvider).exams.single.isDeadline, isTrue);

      // Remove, then undo.
      await tapKey(tester, 'exam-remove-$id');
      expect(find.text('Lab report'), findsNothing);
      expect(find.bySemanticsLabel('Sat 19 Dec, 1 planned'), findsNothing);
      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();
      expect(find.text('Lab report'), findsNWidgets(2));
      await flushTimers(tester);
      expect(tester.takeException(), isNull);
    });

    testWidgets('two exams on one day both show; months can be browsed', (tester) async {
      final c = await pumpPanel(tester);
      c.read(modeProgramsProvider.notifier)
        ..addExam('Maths', day(3))
        ..addExam('Essay', day(3), deadline: true)
        ..addExam('History', DateTime(2027, 1, 8));
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('Tue 15 Dec, 2 planned'), findsOneWidget);
      await tapKey(tester, 'cal-day-2026-12-15');
      expect(find.text('2 entries'), findsOneWidget);
      await tapKey(tester, 'cal-next');
      expect(find.text('January 2027'), findsOneWidget);
      expect(find.bySemanticsLabel('Fri 8 Jan, 1 planned'), findsOneWidget);
      // Tapping a "coming up" row jumps back to its month and day.
      final maths = c.read(modeProgramsProvider).exams.firstWhere((e) => e.title == 'Maths');
      await tapKey(tester, 'upcoming-${maths.id}');
      expect(find.text('December 2026'), findsOneWidget);
      expect(selectedDay(tester), 'Tue 15 Dec');
      await flushTimers(tester);
    });

    testWidgets('caffeine and water: +/− and editing a past day update the table', (tester) async {
      final c = await pumpPanel(tester);
      expect(find.text('Nothing logged in these days yet. Use + above, or tap a day to fill it in.'), findsOneWidget);
      await tapKey(tester, 'caffeine-plus');
      await tapKey(tester, 'caffeine-plus');
      for (var i = 0; i < 3; i++) {
        await tapKey(tester, 'water-plus');
      }
      await tapKey(tester, 'caffeine-minus');
      final t = c.read(modeProgramsProvider).intake.single;
      expect((t.date, t.caffeineCups, t.waterGlasses), (today, 1, 3));
      Finder inRow(String key, String text) =>
          find.descendant(of: find.byKey(ValueKey(key)), matching: find.text(text));
      expect(inRow('intake-row-2026-12-12', '1'), findsOneWidget);
      expect(inRow('intake-row-2026-12-12', '3'), findsOneWidget);
      expect(inRow('intake-row-2026-12-11', '—'), findsNWidgets(2));

      // Fill in yesterday from the table.
      await tapKey(tester, 'intake-row-2026-12-11');
      await tapKey(tester, 'edit-water-plus');
      await tapKey(tester, 'edit-water-plus');
      await tapKey(tester, 'intake-save');
      expect(inRow('intake-row-2026-12-11', '2'), findsOneWidget);
      expect(c.read(modeProgramsProvider).intake.length, 2);
      expect(find.textContaining('Average on 2 logged days'), findsOneWidget);

      // Clear it again, and widen the table.
      await tapKey(tester, 'intake-row-2026-12-11');
      await tapKey(tester, 'intake-clear');
      expect(inRow('intake-row-2026-12-11', '—'), findsNWidgets(2));
      await tapKey(tester, 'intake-range');
      expect(find.byKey(const ValueKey('intake-row-2026-11-29')), findsOneWidget);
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
          ..addExam('A very long subject name for an exam that keeps going', day(1))
          ..addExam('Second', day(1), deadline: true)
          ..addExam('Third', day(1))
          ..addExam('Fourth', day(1))
          ..setIntake(today, caffeineCups: 12, waterGlasses: 30);
        await tester.pumpAndSettle();
        await tapKey(tester, 'cal-day-2026-12-13');
        await tapKey(tester, 'intake-range');
        await flushTimers(tester);
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('Tips and tricks (every mode)', () {
    testWidgets('a section is one line until opened; a tip opens in place', (tester) async {
      final student = MockRepository.modes.firstWhere((m) => m.id == 'student');
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: CompactTipsSection(section: sleepBasicsSection, items: sleepBasicsSection.items, mode: student),
        ),
      ));
      expect(find.text('Sleep basics'), findsOneWidget);
      expect(find.text('5 ideas'), findsOneWidget);
      expect(find.text('Dim and cool'), findsNothing);
      await tester.tap(find.byKey(const ValueKey('tips-header-Sleep basics')));
      await tester.pumpAndSettle();
      expect(find.text('Dim and cool'), findsOneWidget);
      expect(find.text('Lower the lights or use a warm lamp.'), findsNothing);
      await tester.tap(find.byKey(const ValueKey('tip-Dim and cool')));
      await tester.pumpAndSettle();
      expect(find.text('Lower the lights or use a warm lamp.'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('tip-Dim and cool')));
      await tester.pumpAndSettle();
      expect(find.text('Lower the lights or use a warm lamp.'), findsNothing);
    });

    for (final id in ['student', 'athlete', 'shift', 'travel', 'couple', 'elderly', 'baby', 'caretaker']) {
      testWidgets('$id space builds, scrolls and opens its tips without errors', (tester) async {
        tester.view.physicalSize = const Size(360, 640) * 3;
        tester.view.devicePixelRatio = 3;
        addTearDown(tester.view.reset);
        final c = ProviderContainer(overrides: [clockProvider.overrideWithValue(() => now)]);
        addTearDown(c.dispose);
        await tester.pumpWidget(UncontrolledProviderScope(
          container: c,
          child: MaterialApp(home: ModeHubScreen(modeId: id)),
        ));
        await frames(tester);
        final headers = find.byWidgetPredicate(
            (w) => w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith('tips-header-'),
            skipOffstage: false);
        if (const ['shift', 'travel', 'couple', 'elderly'].contains(id)) {
          // No tip cards: Travel and Elderly have one small tip line instead.
          expect(headers, findsNothing);
          expect(find.text('Tips & tricks', skipOffstage: false), findsNothing);
          if (id == 'travel') expect(find.byKey(const ValueKey('travel-tip'), skipOffstage: false), findsOneWidget);
          if (id == 'elderly') expect(find.byKey(const ValueKey('elderly-tip'), skipOffstage: false), findsOneWidget);
          expect(tester.takeException(), isNull);
          return;
        }
        expect(headers, findsWidgets);
        final first = headers.first;
        await tester.ensureVisible(first);
        await frames(tester, 4);
        await tester.tap(first);
        await frames(tester, 6);
        expect(tester.takeException(), isNull);
      });
    }
  });

  testWidgets('Modes tab shows the sleep balance and sleep basics for every mode', (tester) async {
    tester.view.physicalSize = const Size(360, 640) * 3;
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final c = ProviderContainer(overrides: [clockProvider.overrideWithValue(() => now)]);
    addTearDown(c.dispose);
    c.read(activeModeIdProvider.notifier).state = 'couple';
    await tester.pumpWidget(UncontrolledProviderScope(
      container: c,
      child: const MaterialApp(home: ModesScreen()),
    ));
    await frames(tester);
    expect(find.textContaining('Sleep debt', skipOffstage: false), findsOneWidget);
    expect(find.text('Sleep basics', skipOffstage: false), findsOneWidget);
    final use = find.byKey(const ValueKey('use-best-bedtime'), skipOffstage: false);
    if (use.evaluate().isNotEmpty) {
      final best = c.read(sleepBalanceProvider).bestBedtime!;
      await tester.ensureVisible(use);
      await frames(tester, 4);
      await tester.tap(use);
      await frames(tester, 4);
      expect(c.read(scheduleProvider).bedtime, best);
    }
    expect(tester.takeException(), isNull);
  });
}
