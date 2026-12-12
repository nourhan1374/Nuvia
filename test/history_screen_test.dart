import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nuvia/core/api/mock_repository.dart';
import 'package:nuvia/core/api/providers.dart';
import 'package:nuvia/features/sleep_analytics/history_screen.dart';
import 'package:nuvia/features/sleep_analytics/widgets/calendar_heatmap.dart';

// Builds the History tab on phone-sized screens and walks Day → Week →
// Month, checking nothing overflows or throws, with and without data.
// The test font draws every letter as a full square, wider than the app's
// real fonts, so passing here leaves a safety margin on real phones.

Future<ProviderContainer> _pump(
  WidgetTester tester, {
  List<Override> overrides = const [],
  Size size = const Size(390, 844),
  double textScale = 1,
}) async {
  tester.view.physicalSize = size * 3;
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  if (textScale != 1) {
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  }
  final container = ProviderContainer(overrides: overrides);
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: const MaterialApp(home: HistoryScreen()),
    ),
  );
  await tester.pumpAndSettle();
  return container;
}

/// The page's own vertical scroll, not the horizontal night strip or chips.
Finder get _page => find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down).first;

/// Scrolls the open view from top to bottom, so every card gets laid out.
Future<void> _scrollThrough(WidgetTester tester) async {
  for (var i = 0; i < 16; i++) {
    await tester.drag(_page, const Offset(0, -400));
    await tester.pumpAndSettle();
  }
}

/// Opens Day, Week and Month in turn and scrolls each to the bottom.
Future<void> _walkAllViews(WidgetTester tester) async {
  for (final v in ['Day', 'Week', 'Month']) {
    await tester.tap(find.text(v).first);
    await tester.pumpAndSettle();
    await _scrollThrough(tester);
  }
}

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  testWidgets('Day, Week and Month render every card without errors', (tester) async {
    await _pump(tester);
    expect(find.text('Sleep history'), findsOneWidget);
    expect(find.text('35 nights recorded'), findsOneWidget);
    expect(find.text('Estimated sleep timeline'), findsOneWidget);
    await _scrollThrough(tester);
    expect(find.text('Pressure per zone'), findsOneWidget); // the last card is on screen
    expect(find.text('Compared with your usual', skipOffstage: false), findsOneWidget);
    expect(find.text('What may have shaped this night', skipOffstage: false), findsOneWidget);

    await tester.tap(find.text('Week'));
    await tester.pumpAndSettle();
    expect(find.text('7 nights'), findsOneWidget);
    await _scrollThrough(tester);
    expect(find.text('Best night'), findsOneWidget);
    expect(find.text('Sleep schedule', skipOffstage: false), findsOneWidget);

    await tester.tap(find.text('Month'));
    await tester.pumpAndSettle();
    expect(find.text('30 nights'), findsOneWidget);
    expect(find.text('Your month'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  // Any overflow fails the test, so these walk every card at each size.
  for (final (name, size, scale) in [
    ('small Android phone (360 × 640)', const Size(360, 640), 1.0),
    ('smallest phone (320 × 568)', const Size(320, 568), 1.0),
    ('larger system text (1.3×)', const Size(390, 844), 1.3),
  ]) {
    testWidgets('no overflow on a $name', (tester) async {
      await _pump(tester, size: size, textScale: scale);
      await _walkAllViews(tester);
      expect(tester.takeException(), isNull);
    });
  }

  for (final count in [1, 2, 8]) {
    testWidgets('works with only $count recorded ${count == 1 ? 'night' : 'nights'}', (tester) async {
      await _pump(tester, overrides: [historyProvider.overrideWithValue(MockRepository.nights(count))]);
      expect(find.text('$count ${count == 1 ? 'night' : 'nights'} recorded'), findsOneWidget);
      await _walkAllViews(tester);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('older/newer buttons move between nights', (tester) async {
    final c = await _pump(tester);
    expect(c.read(selectedNightProvider), 0);
    await tester.tap(find.byTooltip('Older night'));
    await tester.pumpAndSettle();
    expect(c.read(selectedNightProvider), 1);
    await tester.tap(find.byTooltip('Newer night'));
    await tester.pumpAndSettle();
    expect(c.read(selectedNightProvider), 0);
  });

  testWidgets('a calendar cell in Month opens that night in Day', (tester) async {
    final c = await _pump(tester);
    await tester.tap(find.text('Month'));
    await tester.pumpAndSettle();
    final night = c.read(historyProvider)[3];
    final cell = find.bySemanticsLabel(RegExp('^${_weekday(night.date)} ${night.date.day} '));
    await tester.ensureVisible(cell);
    await tester.pumpAndSettle();
    await tester.tap(cell);
    await tester.pumpAndSettle();
    expect(c.read(selectedNightProvider), 3);
    expect(find.text('Estimated sleep timeline'), findsOneWidget);
  });

  testWidgets('a night with no recording leaves a gap in the calendar, not a shift', (tester) async {
    final all = MockRepository.nights(15);
    final nights = [...all]..removeAt(7); // one evening without the mattress
    var opened = -1;
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: CalendarHeatmap(nights: nights, onSelect: (i) => opened = i)),
    ));
    await tester.pumpAndSettle();

    Finder cellFor(DateTime d) => find.bySemanticsLabel(RegExp('^${_weekday(d)} ${d.day} '));
    // Two nights a week apart, either side of the gap, share a column.
    final before = all[10].date, after = all[3].date;
    expect(tester.getCenter(cellFor(before)).dx, closeTo(tester.getCenter(cellFor(after)).dx, 0.5));
    expect(cellFor(all[7].date), findsNothing);

    // Tapping still opens the right night (its index in the list given).
    await tester.tap(cellFor(after));
    expect(nights[opened].date, after);
  });

  testWidgets('a new user sees the empty state on every view', (tester) async {
    await _pump(tester, overrides: [historyProvider.overrideWithValue(const [])]);
    expect(find.text('No nights recorded yet'), findsOneWidget);
    expect(find.text('Nothing recorded yet'), findsOneWidget);
    for (final v in ['Week', 'Month', 'Day']) {
      await tester.tap(find.text(v));
      await tester.pumpAndSettle();
      expect(find.text('No nights recorded yet'), findsOneWidget);
    }
    expect(tester.takeException(), isNull);
  });
}

String _weekday(DateTime d) => const ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'][d.weekday - 1];
