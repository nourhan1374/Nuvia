import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nuvia/core/api/mock_repository.dart';
import 'package:nuvia/core/api/providers.dart';
import 'package:nuvia/core/models/sleep_night.dart';
import 'package:nuvia/core/widgets/common.dart';
import 'package:nuvia/features/personalization/logic/mode_insights.dart';
import 'package:nuvia/features/personalization/state/mode_insight_providers.dart';
import 'package:nuvia/features/personalization/state/mode_programs.dart';
import 'package:nuvia/features/personalization/state/personalization_providers.dart';
import 'package:nuvia/features/personalization/widgets/programs/shift_panel.dart';
import 'package:nuvia/features/personalization/widgets/programs/travel_panel.dart';

// Shift Worker and Travel & Jet Lag, with a fixed "now" (Saturday
// 12 December 2026, noon) and sleep history built around it.

final now = DateTime(2026, 12, 12, 12);
final today = DateTime(2026, 12, 12);
DateTime day(int offset) => DateTime(2026, 12, 12 + offset);

SleepNight night(DateTime morning, {int minutes = 470, int bedHour = 23}) => SleepNight(
      date: DateTime(morning.year, morning.month, morning.day),
      score: 80,
      timeInBedMin: minutes,
      bedtime: DateTime(morning.year, morning.month, morning.day - (bedHour >= 12 ? 1 : 0), bedHour),
      stages: [StageSegment(SleepStage.light, 0, minutes.toDouble())],
      heartRate: const [56],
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

final history = [for (var i = 0; i < 20; i++) night(day(-i), minutes: 450 + (i % 3) * 20)];

ProviderContainer container() {
  final c = ProviderContainer(overrides: [
    clockProvider.overrideWithValue(() => now),
    historyProvider.overrideWithValue(history),
  ]);
  addTearDown(c.dispose);
  return c;
}

Future<ProviderContainer> pump(WidgetTester tester, String modeId, {Size size = const Size(390, 844)}) async {
  tester.view.physicalSize = size * 3;
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  final c = container();
  final mode = MockRepository.modes.firstWhere((m) => m.id == modeId);
  await tester.pumpWidget(UncontrolledProviderScope(
    container: c,
    child: MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: modeId == 'shift' ? ShiftPanel(mode: mode) : TravelPanel(mode: mode),
        ),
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

Future<void> flushTimers(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 6));
  await tester.pumpAndSettle();
}

String textOf(WidgetTester tester, String key) => tester.widget<Text>(find.byKey(ValueKey(key))).data!;

String statusOf(WidgetTester tester) => tester
    .widget<Text>(find.descendant(of: find.byKey(const ValueKey('trip-status')), matching: find.byType(Text)))
    .data!;

TripPlan trip(String name, int depart, int back, {int diffMin = 420}) => TripPlan(
    destination: name,
    departure: day(depart),
    returnDate: day(back),
    destinationOffsetMin: 120 + diffMin,
    homeOffsetMin: 120);

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  group('Shift Worker logic', () {
    test('rota counts and clearing a range', () {
      final c = container();
      final n = c.read(modeProgramsProvider.notifier);
      n.applyPattern(day(0), [ShiftType.night, ShiftType.night, ShiftType.off], days: 6);
      expect(rotaCounts(c.read(modeProgramsProvider).shifts, day(0), 6), {ShiftType.night: 4, ShiftType.off: 2});
      n.clearShifts(day(2), 2);
      expect(rotaCounts(c.read(modeProgramsProvider).shifts, day(0), 6), {ShiftType.night: 3, ShiftType.off: 1});
    });

    test('a span past midnight is drawn as two pieces', () {
      expect(daySpans(const TimeOfDay(hour: 8, minute: 0), const TimeOfDay(hour: 15, minute: 0)),
          [(8 / 24, 15 / 24)]);
      expect(daySpans(const TimeOfDay(hour: 23, minute: 0), const TimeOfDay(hour: 7, minute: 0)),
          [(23 / 24, 1.0), (0.0, 7 / 24)]);
      expect(daySpans(const TimeOfDay(hour: 0, minute: 0), const TimeOfDay(hour: 0, minute: 0)), isEmpty);
    });
  });

  group('Shift Worker panel', () {
    testWidgets('setting a shift fills the calendar, the windows and the pattern', (tester) async {
      final c = await pump(tester, 'shift');
      expect(textOf(tester, 'rota-range'), 'Mon 7 Dec – Sun 20 Dec');
      expect(textOf(tester, 'rota-counts'), 'No shifts in these two weeks yet.');
      expect(find.text('Add working shifts to the rota to get sleep windows.'), findsOneWidget);

      await tapKey(tester, 'rota-day-2026-12-14');
      await tapKey(tester, 'shift-option-night');
      expect(c.read(modeProgramsProvider).shifts.single.type, ShiftType.night);
      expect(textOf(tester, 'rota-counts'), '1 night');
      expect(c.read(shiftInsightProvider).pattern, 'Fixed night');
      expect(find.text('Fixed night'), findsNWidgets(2)); // the badge and the fill button
      expect(find.byKey(const ValueKey('window-0')), findsOneWidget);
      expect(find.descendant(of: find.byKey(const ValueKey('window-detail')), matching: find.textContaining('Sleep 08:00')),
          findsOneWidget);

      // Change it to a day off: no working shift, so no window.
      await tapKey(tester, 'rota-day-2026-12-14');
      await tapKey(tester, 'shift-option-off');
      expect(textOf(tester, 'rota-counts'), '1 off');
      expect(find.byKey(const ValueKey('window-0')), findsNothing);
      // And back to no shift at all.
      await tapKey(tester, 'rota-day-2026-12-14');
      await tapKey(tester, 'shift-option-clear');
      expect(c.read(modeProgramsProvider).shifts, isEmpty);
      expect(tester.takeException(), isNull);
    });

    testWidgets('patterns fill from today, clear has Undo, weeks can be browsed', (tester) async {
      final c = await pump(tester, 'shift');
      await tapKey(tester, 'pattern-Rotating 2-2-2');
      final shifts = c.read(modeProgramsProvider).shifts;
      expect(shifts.length, 9); // Sat 12 → Sun 20
      expect(shifts.first.date, today);
      expect(find.text('Rotating'), findsOneWidget);
      expect(find.byKey(const ValueKey('window-2')), findsOneWidget); // three windows on the timeline

      await tapKey(tester, 'window-1');
      final w = c.read(shiftInsightProvider).windows[1];
      expect(find.descendant(of: find.byKey(const ValueKey('window-detail')), matching: find.text(w.note)),
          findsOneWidget);

      await flushTimers(tester);
      await tapKey(tester, 'rota-clear');
      expect(c.read(modeProgramsProvider).shifts, isEmpty);
      await tapIt(tester, find.text('Undo'));
      expect(c.read(modeProgramsProvider).shifts.length, 9);

      await tapKey(tester, 'rota-next');
      expect(textOf(tester, 'rota-range'), 'Mon 21 Dec – Sun 3 Jan');
      expect(textOf(tester, 'rota-counts'), 'No shifts in these two weeks yet.');
      await tapKey(tester, 'rota-prev');
      await tapKey(tester, 'rota-prev');
      expect(textOf(tester, 'rota-range'), 'Mon 23 Nov – Sun 6 Dec');
      await flushTimers(tester);
      expect(tester.takeException(), isNull);
    });

    testWidgets('correcting a sleep type changes the baselines table', (tester) async {
      final c = await pump(tester, 'shift');
      expect(find.byKey(const ValueKey('baseline-nap')), findsNothing);
      final first = c.read(recentSessionsProvider).first.$1;
      await tapKey(tester, 'sleep-type-${sleepKey(first.bedtime)}');
      await tapKey(tester, 'relabel-nap');
      expect(c.read(modeProgramsProvider).sleepLabels[sleepKey(first.bedtime)], 'nap');
      expect(find.byKey(const ValueKey('baseline-nap')), findsOneWidget);
      expect(find.text('Nap ✎'), findsOneWidget);
      // Back to the detected label removes the correction.
      await tapKey(tester, 'sleep-type-${sleepKey(first.bedtime)}');
      await tapKey(tester, 'relabel-night');
      expect(c.read(modeProgramsProvider).sleepLabels, isEmpty);
      await flushTimers(tester);
      expect(tester.takeException(), isNull);
    });
  });

  group('Travel logic', () {
    test('trip phase and status follow the dates', () {
      expect(tripStatus(trip('A', 5, 12), now), 'Leaves in 5 days');
      expect(tripStatus(trip('A', 1, 6), now), 'Leaves tomorrow');
      expect(tripStatus(trip('A', -2, 4), now), 'Away · day 3 of 7');
      expect(tripStatus(trip('A', -9, -3), now), 'Home for 3 days · readjusting');
      expect(tripPhase(trip('A', -30, -20), now), TripPhase.done);
      expect(travelTips(TripPhase.away), isNotEmpty);
      expect(travelTips(null), isNotEmpty);
    });

    test('past trips: archive, remove, undo, saved, and kept out of the baseline', () {
      final c = container();
      final n = c.read(modeProgramsProvider.notifier);
      n.setTrip(trip('Tokyo', -9, -3));
      final withTrip = c.read(baselineHistoryProvider).length;
      expect(withTrip, history.length - 6);
      n.archiveTrip();
      expect(c.read(modeProgramsProvider).trip, isNull);
      expect(c.read(modeProgramsProvider).pastTrips.single.destination, 'Tokyo');
      expect(c.read(baselineHistoryProvider).length, withTrip); // still left out
      final back = ModePrograms.fromJson(c.read(modeProgramsProvider).toJson());
      expect(back.pastTrips.single.key, c.read(modeProgramsProvider).pastTrips.single.key);
      final t = c.read(modeProgramsProvider).pastTrips.single;
      n.removePastTrip(t.key);
      expect(c.read(baselineHistoryProvider).length, history.length);
      n.restorePastTrip(t);
      expect(c.read(modeProgramsProvider).pastTrips.single.destination, 'Tokyo');
    });
  });

  group('Travel panel', () {
    testWidgets('plan, edit and remove a trip; the plan and pass follow', (tester) async {
      final c = await pump(tester, 'travel');
      expect(find.text('NO TRIP PLANNED'), findsOneWidget);
      final firstTip = textOf(tester, 'travel-tip');
      await tapKey(tester, 'travel-tip-next');
      expect(textOf(tester, 'travel-tip'), isNot(firstTip));

      await tapKey(tester, 'trip-add');
      await tester.enterText(find.byType(TextField).last, 'Tokyo');
      await tapKey(tester, 'trip-save');
      final t = c.read(modeProgramsProvider).trip!;
      expect((t.destination, t.departure, t.returnDate, t.differenceMin), ('Tokyo', day(5), day(12), 120));
      expect(textOf(tester, 'trip-destination'), 'TOKYO');
      expect(statusOf(tester), 'Leaves in 5 days');
      // +2 h east: two days of shifting before departure, then back after return.
      expect(find.byKey(ValueKey('plan-row-${isoDay(day(3))}')), findsOneWidget);
      expect(find.byKey(ValueKey('plan-row-${isoDay(day(4))}')), findsOneWidget);
      expect(find.byKey(ValueKey('plan-row-${isoDay(day(12))}')), findsOneWidget);
      expect(find.text('Progress starts after you return, in 12 days.'), findsOneWidget);
      expect(find.byKey(ValueKey('trip-row-${t.key}')), findsOneWidget);
      await flushTimers(tester);

      // Edit: rename.
      await tapKey(tester, 'trip-edit');
      await tester.enterText(find.byType(TextField).last, 'Osaka');
      await tapKey(tester, 'trip-save');
      expect(c.read(modeProgramsProvider).trip!.destination, 'Osaka');
      expect(textOf(tester, 'trip-destination'), 'OSAKA');
      await flushTimers(tester);

      // Remove, then undo.
      await tapKey(tester, 'trip-remove');
      expect(c.read(modeProgramsProvider).trip, isNull);
      expect(find.text('NO TRIP PLANNED'), findsOneWidget);
      await tapIt(tester, find.text('Undo'));
      expect(c.read(modeProgramsProvider).trip!.destination, 'Osaka');
      await flushTimers(tester);
      expect(tester.takeException(), isNull);
    });

    testWidgets('after a trip: progress, next trip archives it, past trips can be removed', (tester) async {
      final c = await pump(tester, 'travel');
      c.read(modeProgramsProvider.notifier).setTrip(trip('Paris', -9, -3, diffMin: -60));
      await tester.pumpAndSettle();
      expect(statusOf(tester), 'Home for 3 days · readjusting');
      expect(find.byKey(const ValueKey('return-percent')), findsOneWidget);
      expect(textOf(tester, 'trips-excluded'), '6 travel nights are left out of your baseline.');

      await tapKey(tester, 'trip-next');
      await tester.enterText(find.byType(TextField).last, 'Cairo');
      await tapKey(tester, 'trip-save');
      final p = c.read(modeProgramsProvider);
      expect(p.trip!.destination, 'Cairo');
      expect(p.pastTrips.single.destination, 'Paris');
      expect(find.text('Cairo (current)'), findsOneWidget);
      await flushTimers(tester);

      final paris = p.pastTrips.single;
      await tapKey(tester, 'trip-delete-${paris.key}');
      expect(c.read(modeProgramsProvider).pastTrips, isEmpty);
      expect(textOf(tester, 'trips-excluded'), 'No recorded nights are left out right now.');
      await tapIt(tester, find.text('Undo'));
      expect(c.read(modeProgramsProvider).pastTrips.single.destination, 'Paris');
      await flushTimers(tester);
      expect(tester.takeException(), isNull);
    });

    testWidgets("a 7-hour trip starts shifting 3 days ahead, with tonight's step on top", (tester) async {
      final c = await pump(tester, 'travel');
      c.read(modeProgramsProvider.notifier).setTrip(trip('Tokyo', 2, 6));
      await tester.pumpAndSettle();
      expect(statusOf(tester), 'Leaves in 2 days');
      final before = c.read(jetLagPlanProvider).where((d) => d.beforeTrip).toList();
      expect(before.map((d) => d.date), [day(-1), day(0), day(1)]);
      expect(find.byKey(const ValueKey('plan-tonight')), findsOneWidget);
      expect(find.textContaining('Tonight: bed ${tod(before[1].bedtime)}'), findsOneWidget);
    });
  });

  for (final (name, size) in [
    ('smallest phone (320 × 568)', const Size(320, 568)),
    ('small Android phone (360 × 640)', const Size(360, 640)),
    ('tablet (800 × 1280)', const Size(800, 1280)),
  ]) {
    testWidgets('Shift Worker: no overflow on a $name, with data', (tester) async {
      final c = await pump(tester, 'shift', size: size);
      c.read(modeProgramsProvider.notifier).applyPattern(day(-5), [
        ShiftType.day,
        ShiftType.evening,
        ShiftType.night,
        ShiftType.off,
      ], days: 20);
      await tester.pumpAndSettle();
      await tapKey(tester, 'window-2');
      expect(tester.takeException(), isNull);
    });

    testWidgets('Travel: no overflow on a $name, with data', (tester) async {
      final c = await pump(tester, 'travel', size: size);
      final n = c.read(modeProgramsProvider.notifier);
      n.setTrip(trip('A very long destination name, far away', -12, -6, diffMin: -600));
      n.archiveTrip();
      n.setTrip(trip('Los Angeles', -1, 9, diffMin: -600));
      await tester.pumpAndSettle();
      await tapKey(tester, 'travel-tip-next');
      expect(tester.takeException(), isNull);
    });
  }
}
