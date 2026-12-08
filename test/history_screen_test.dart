import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nuvia/core/api/providers.dart';
import 'package:nuvia/features/sleep_analytics/history_screen.dart';

// Builds the History tab on a phone-sized screen and walks Day → Week →
// Month, checking nothing overflows or throws, with and without data.

Future<ProviderContainer> _pump(WidgetTester tester, {List<Override> overrides = const []}) async {
  tester.view.physicalSize = const Size(1170, 2532); // a 390 × 844 pt phone
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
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

Future<void> _scrollThrough(WidgetTester tester) async {
  final scroll = find.byType(Scrollable).last;
  for (var i = 0; i < 12; i++) {
    await tester.drag(scroll, const Offset(0, -500));
    await tester.pumpAndSettle();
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
    expect(find.text('Compared with your usual', skipOffstage: false), findsOneWidget);
    expect(find.text('What may have shaped this night', skipOffstage: false), findsOneWidget);
    expect(find.text('Pressure per zone', skipOffstage: false), findsOneWidget);

    await tester.tap(find.text('Week'));
    await tester.pumpAndSettle();
    expect(find.text('7 nights'), findsOneWidget);
    await _scrollThrough(tester);
    expect(find.text('Sleep schedule', skipOffstage: false), findsOneWidget);
    expect(find.text('Best night', skipOffstage: false), findsOneWidget);

    await tester.tap(find.text('Month'));
    await tester.pumpAndSettle();
    expect(find.text('30 nights'), findsOneWidget);
    expect(find.text('Your month'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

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
