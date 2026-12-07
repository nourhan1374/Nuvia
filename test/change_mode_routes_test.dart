import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:nuvia/core/navigation/app_router.dart';

// Change mode is opened from Profile, from a mode's space and from the Modes
// tab. Profile and a mode's space are pages shown above the tab shell, so the
// screens they open must not live inside the shell: pushing a shell route from
// above the shell builds a second shell and crashes with
// '!keyReservation.contains(key)'.

List<String> _paths(List<RouteBase> routes) => [
      for (final r in routes) ...[
        if (r is GoRoute) r.path,
        ..._paths(r.routes),
      ],
    ];

void main() {
  testWidgets('Change mode and Mode details are top-level routes, not inside the tab shell', (tester) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final router = container.read(routerProvider);
    addTearDown(router.dispose);

    final topLevel = router.configuration.routes;
    final topPaths = [for (final r in topLevel) if (r is GoRoute) r.path];
    expect(topPaths, containsAll(['/profile', '/hub/:id', '/modes/change', '/modes/:id']));
    // "change" must be matched before ":id".
    expect(topPaths.indexOf('/modes/change'), lessThan(topPaths.indexOf('/modes/:id')));

    final shell = topLevel.whereType<StatefulShellRoute>().single;
    final inShell = _paths(shell.routes);
    expect(inShell, contains('/modes'));
    expect(inShell, isNot(contains('change')));
    expect(inShell, isNot(contains(':id')));
    // The shell must come after them, or '/modes/…' could be claimed by it.
    expect(topLevel.indexOf(shell), greaterThan(topLevel.indexWhere((r) => r is GoRoute && r.path == '/modes/:id')));
  });

  testWidgets('the same route layout can push Change mode from a page above the shell', (tester) async {
    // A small router with the app's layout: tabs in a StatefulShellRoute,
    // Profile and a mode space above it, Change mode / Mode details top-level.
    Widget page(String name) => Scaffold(body: Center(child: Text(name)));
    final router = GoRouter(
      initialLocation: '/home',
      routes: [
        GoRoute(path: '/profile', builder: (c, s) => page('profile')),
        GoRoute(path: '/hub/:id', builder: (c, s) => page('hub')),
        GoRoute(path: '/modes/change', builder: (c, s) => page('change')),
        GoRoute(path: '/modes/:id', builder: (c, s) => page('details')),
        StatefulShellRoute.indexedStack(
          builder: (c, s, shell) => shell,
          branches: [
            StatefulShellBranch(routes: [GoRoute(path: '/home', builder: (c, s) => page('home'))]),
            StatefulShellBranch(routes: [GoRoute(path: '/modes', builder: (c, s) => page('modes'))]),
          ],
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));

    // Home → Profile → Change mode → back → back.
    router.push('/profile');
    await tester.pumpAndSettle();
    router.push('/modes/change');
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('change'), findsOneWidget);
    router.pop();
    await tester.pumpAndSettle();
    expect(find.text('profile'), findsOneWidget);
    router.pop();
    await tester.pumpAndSettle();
    expect(find.text('home'), findsOneWidget);

    // Modes tab → mode space → Change mode, and mode space → Mode details.
    router.go('/modes');
    await tester.pumpAndSettle();
    router.push('/hub/student');
    await tester.pumpAndSettle();
    router.push('/modes/change');
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('change'), findsOneWidget);
    router.pop();
    await tester.pumpAndSettle();
    router.push('/modes/student');
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('details'), findsOneWidget);
  });
}
