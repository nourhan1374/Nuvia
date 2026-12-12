import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nuvia/core/api/mock_repository.dart';
import 'package:nuvia/core/api/providers.dart';
import 'package:nuvia/core/models/sleep_night.dart';
import 'package:nuvia/core/widgets/common.dart';
import 'package:nuvia/features/personalization/hub/mode_hub_screen.dart';
import 'package:nuvia/features/personalization/logic/mode_insights.dart';
import 'package:nuvia/features/personalization/state/mode_insight_providers.dart';
import 'package:nuvia/features/personalization/state/mode_programs.dart';
import 'package:nuvia/features/personalization/state/personalization_models.dart';
import 'package:nuvia/features/personalization/state/personalization_providers.dart';
import 'package:nuvia/features/personalization/widgets/programs/baby_panel.dart';
import 'package:nuvia/features/personalization/widgets/programs/couple_panel.dart';
import 'package:nuvia/features/personalization/widgets/programs/elderly_panel.dart';

// Couple, Elderly and Baby & Parent, with a fixed "now" (Saturday
// 12 December 2026, noon) and nights built around it.

final now = DateTime(2026, 12, 12, 12);
final today = DateTime(2026, 12, 12);
DateTime day(int offset) => DateTime(2026, 12, 12 + offset);

/// A night ending on [morning]; [wakes] are (start minute, length) awake
/// segments, [moveAt] 10-minute slots with strong movement.
SleepNight night(DateTime morning,
    {int minutes = 480,
    int bedHour = 23,
    List<(double, double)> wakes = const [],
    int bedExits = 0,
    Set<int> moveAt = const {},
    int score = 80}) {
  final points = (minutes / 10).ceil();
  return SleepNight(
    date: DateTime(morning.year, morning.month, morning.day),
    score: score,
    timeInBedMin: minutes,
    bedtime: DateTime(morning.year, morning.month, morning.day - (bedHour >= 12 ? 1 : 0), bedHour),
    stages: [
      const StageSegment(SleepStage.awake, 0, 0),
      StageSegment(SleepStage.light, 0, minutes.toDouble()),
      for (final (s, d) in wakes) StageSegment(SleepStage.awake, s, d),
    ],
    heartRate: List.filled(points, 58),
    respiration: List.filled(points, 15),
    movement: [for (var i = 0; i < points; i++) moveAt.contains(i) ? 0.9 : 0.1],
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

/// My nights: one wake-up at 01:00 (minute 120) each night, and on recent
/// nights a bed exit; the night before last has two exits.
final mine = [
  for (var i = 0; i < 20; i++)
    night(day(-i),
        wakes: [(120, 10), if (i == 1) (300, 12)],
        bedExits: i == 1 ? 2 : 1,
        score: 70 + i % 5),
];

/// The partner moves right before my wake-up on even nights only.
final partner = [for (var i = 0; i < 14; i++) night(day(-i), moveAt: i.isEven ? {12} : const {}, score: 60 + i)];

/// The child: in bed at 19:00, wakings at 23:00 and 02:00 (inside the
/// parent's night hours), the second one a bed exit.
final child = [
  for (var i = 0; i < 7; i++)
    night(day(-i), bedHour: 19, minutes: 640 - i * 30, wakes: [(240, 5), (420, 8 + i.toDouble())], bedExits: 1),
];

ProviderContainer container() {
  final c = ProviderContainer(overrides: [
    clockProvider.overrideWithValue(() => now),
    historyProvider.overrideWithValue(mine),
    partnerHistoryProvider.overrideWithValue(partner),
    childHistoryProvider.overrideWithValue(child),
  ]);
  addTearDown(c.dispose);
  return c;
}

Future<ProviderContainer> pump(WidgetTester tester, String modeId,
    {Size size = const Size(390, 844), void Function(ProviderContainer c)? setup}) async {
  tester.view.physicalSize = size * 3;
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  final c = container();
  setup?.call(c);
  final mode = MockRepository.modes.firstWhere((m) => m.id == modeId);
  final Widget panel = switch (modeId) {
    'couple' => CouplePanel(mode: mode),
    'elderly' => ElderlyPanel(mode: mode),
    _ => BabyPanel(mode: mode),
  };
  await tester.pumpWidget(UncontrolledProviderScope(
    container: c,
    child: MaterialApp(
      home: Scaffold(body: SingleChildScrollView(padding: const EdgeInsets.all(20), child: panel)),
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

void setUpChild(ProviderContainer c, {int age = 1}) => c.read(modeProgramsProvider.notifier).updateBaby((b) =>
    b.copyWith(childName: 'Mia', ownBedConfirmed: true, childTopperConfirmed: true, ageBand: age));

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  group('logic', () {
    test('disturbances per night match the totals', () {
      final nights = disturbanceByNight(mine, partner);
      expect(nights.length, 7);
      expect(nights.map((n) => n.afterMovement), [1, 0, 1, 0, 1, 0, 1]);
      final total = partnerDisturbance(mine, partner);
      expect((total.wakeUps, total.afterMovement, total.nights), (8, 4, 7));
      expect(disturbanceByNight(mine, partner, nights: 14).length, 14);
    });

    test('recommended sleep follows the age band', () {
      expect(recommendedSleepHours(0), (12, 16));
      expect(recommendedSleepHours(1), (10, 14));
      expect(recommendedSleepHours(2), (9, 12));
    });

    test('child nights only after setup; notices per night follow the switches', () {
      final c = container();
      expect(c.read(childNightsProvider), isEmpty);
      setUpChild(c);
      expect(c.read(childNightsProvider).length, 7);
      final notices = c.read(babyNoticesForNightProvider(3));
      expect(notices.length, 2);
      expect(notices.where((n) => n.title == 'Mia left the bed').length, 1);
      c.read(modeProgramsProvider.notifier).updateBaby((b) => b.copyWith(notifyWakings: false));
      expect(c.read(babyNoticesForNightProvider(3)).where((n) => n.wouldSend).length, 1);
    });
  });

  group('Couple', () {
    testWidgets('add a partner, swap sides, compare nights, share, remove with undo', (tester) async {
      final c = await pump(tester, 'couple');
      expect(find.text('Add partner'), findsOneWidget);
      expect(find.byKey(ValueKey('couple-night-${isoDay(today)}')), findsNothing);

      await tapKey(tester, 'bed-partner');
      await tester.enterText(find.byType(TextField).last, 'Sam');
      await tapKey(tester, 'partner-save');
      expect(c.read(modeProgramsProvider).couple.partnerName, 'Sam');
      expect(find.byKey(ValueKey('couple-night-${isoDay(today)}')), findsOneWidget);
      expect(find.byKey(ValueKey('couple-night-${isoDay(day(-6))}')), findsOneWidget);
      expect(textOf(tester, 'couple-avg-partner'), '—'); // private
      expect(find.byIcon(Icons.lock_rounded), findsWidgets);

      await tapKey(tester, 'bed-swap');
      expect(c.read(modeProgramsProvider).couple.mySide, BedSide.right);
      expect(textOf(tester, 'bed-side'), 'You sleep on the right');

      // The partner shares (demo switch): their averages appear.
      await flushTimers(tester);
      await tapIt(tester, find.descendant(of: find.byKey(const ValueKey('share-theirs')), matching: find.byType(Switch)));
      expect(textOf(tester, 'couple-avg-partner'), '63'); // scores 60..66
      await tapIt(tester, find.text('14 nights').first);
      expect(find.byKey(ValueKey('couple-night-${isoDay(day(-13))}')), findsOneWidget);
      await flushTimers(tester);

      // Remove, then undo.
      await tapKey(tester, 'bed-partner');
      await tapKey(tester, 'partner-remove');
      expect(c.read(modeProgramsProvider).couple.hasPartner, isFalse);
      expect(find.text('Add partner'), findsOneWidget);
      await tapIt(tester, find.text('Undo'));
      expect(c.read(modeProgramsProvider).couple.partnerName, 'Sam');
      await flushTimers(tester);
      expect(tester.takeException(), isNull);
    });

    testWidgets('disturbances follow the range and the mode setting', (tester) async {
      final mode = MockRepository.modes.firstWhere((m) => m.id == 'couple');
      final c = await pump(tester, 'couple',
          setup: (c) => c.read(modeProgramsProvider.notifier).updateCouple((x) => x.copyWith(partnerName: 'Sam')));
      expect(textOf(tester, 'disturb-share'), '50%'); // 4 of 8 wake-ups
      c.read(modePreferencesProvider.notifier).save(
          'couple', ModePreferences(goalHours: mode.defaultGoalHours, settings: const {'Partner disturbance insights': false}));
      await tester.pumpAndSettle();
      expect(find.text('Turned off in mode settings.'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('Elderly', () {
    testWidgets('pick a night: line, exits table and notices follow it', (tester) async {
      final c = await pump(tester, 'elderly');
      expect(textOf(tester, 'night-label'), 'Last night');
      expect(c.read(elderlyNoticesForNightProvider(0)).where((n) => n.title.startsWith('Not back')).length, 1);

      await tapKey(tester, 'night-older');
      expect(textOf(tester, 'night-label'), 'Night to Friday 11');
      // That night had two times out of bed: 22 and 26 minutes.
      expect(find.text('22 min'), findsOneWidget);
      expect(find.text('26 min'), findsOneWidget);

      // A longer limit means nothing would be sent for 22 / 26 minutes.
      await tapIt(tester, find.text('30 min'));
      expect(c.read(modeProgramsProvider).elderly.noReturnMin, 30);
      expect(c.read(elderlyNoticesForNightProvider(1)), isEmpty);
      expect(find.text('Nothing would have been sent.'), findsOneWidget);

      await tapKey(tester, 'night-newer');
      expect(textOf(tester, 'night-label'), 'Last night');
      expect(find.byKey(const ValueKey('activity-summary')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('one simple tip at a time', (tester) async {
      await pump(tester, 'elderly');
      final first = textOf(tester, 'elderly-tip');
      await tapKey(tester, 'elderly-tip-next');
      expect(textOf(tester, 'elderly-tip'), isNot(first));
    });
  });

  group('Baby & Parent', () {
    testWidgets('one profile: setup steps, then nights, notices and the age range', (tester) async {
      final c = await pump(tester, 'baby');
      expect(find.text('Nights appear once the profile setup above is complete.'), findsOneWidget);
      await tapKey(tester, 'step-name');
      await tester.enterText(find.byType(TextField).last, 'Mia');
      await tapKey(tester, 'child-name-save');
      await tapKey(tester, 'step-bed');
      await tapKey(tester, 'step-topper');
      expect(c.read(modeProgramsProvider).baby.setupComplete, isTrue);
      expect(find.text('Ready'), findsOneWidget);

      // Last night: 10 h, within 10–14 h for 2–4 yrs.
      expect(textOf(tester, 'child-range'), 'within 10–14 h for 2–4 yrs');
      // Same night against the 0–1 range (12–16 h): below.
      await tapIt(tester, find.text('0–1 yrs'));
      expect(c.read(modeProgramsProvider).baby.ageBand, 0);
      expect(textOf(tester, 'child-range'), startsWith('below 12–16 h for 0–1 yrs'));
      expect(textOf(tester, 'child-age-hint'), startsWith('Recommended: 12–16 h'));

      // Pick another night: duration and notices follow.
      await tapKey(tester, 'child-night-3');
      expect(textOf(tester, 'child-slept'), c.read(childNightsProvider)[3].slept);
      expect(find.text('2 of 2 would be sent that night'), findsOneWidget);
      await tapIt(tester, find.descendant(of: find.byKey(const ValueKey('notify-wakings')), matching: find.byType(Switch)));
      expect(find.text('1 of 2 would be sent that night'), findsOneWidget);

      // The parent's own sleep can be hidden.
      expect(find.byKey(const ValueKey('parent-summary')), findsOneWidget);
      await tapIt(tester, find.descendant(of: find.byKey(const ValueKey('track-parent')), matching: find.byType(Switch)));
      expect(find.byKey(const ValueKey('parent-summary')), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the mode space asks for the age only once', (tester) async {
      tester.view.physicalSize = const Size(390, 844) * 3;
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final c = container();
      setUpChild(c, age: 2);
      await tester.pumpWidget(
          UncontrolledProviderScope(container: c, child: const MaterialApp(home: ModeHubScreen(modeId: 'baby'))));
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(find.byType(SegmentedPill, skipOffstage: false), findsOneWidget); // the profile's age only
      expect(find.text('Parent playbook', skipOffstage: false), findsNothing);
      expect(find.textContaining('for 5–8 yrs (age from the child profile)', skipOffstage: false), findsOneWidget);
      // Changing the age in the profile updates the stories filter.
      c.read(modeProgramsProvider.notifier).updateBaby((b) => b.copyWith(ageBand: 0));
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(find.textContaining('for 0–1 yrs (age from the child profile)', skipOffstage: false), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  for (final (name, size) in [
    ('smallest phone (320 × 568)', const Size(320, 568)),
    ('small Android phone (360 × 640)', const Size(360, 640)),
    ('tablet (800 × 1280)', const Size(800, 1280)),
  ]) {
    for (final id in ['couple', 'elderly', 'baby']) {
      testWidgets('$id: no overflow on a $name, with data', (tester) async {
        await pump(tester, id, size: size, setup: (c) {
          c.read(modeProgramsProvider.notifier)
            ..updateCouple((x) => x.copyWith(partnerName: 'Alexandria-Marie', partnerShares: true, iShare: true))
            ..updateBaby((b) => b.copyWith(
                childName: 'Maximilian', ownBedConfirmed: true, childTopperConfirmed: true, ageBand: 2));
        });
        expect(tester.takeException(), isNull);
      });
    }
  }
}
