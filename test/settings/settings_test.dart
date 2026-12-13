import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nuvia/core/api/providers.dart';
import 'package:nuvia/core/models/user_profile.dart';
import 'package:nuvia/core/navigation/app_router.dart';
import 'package:nuvia/features/personalization/reminders/reminder_planner.dart';
import 'package:nuvia/features/personalization/reminders/reminder_scheduler.dart';
import 'package:nuvia/features/personalization/reminders/reminder_sync.dart';
import 'package:nuvia/features/personalization/state/mode_insight_providers.dart';
import 'package:nuvia/features/personalization/state/mode_programs.dart';
import 'package:nuvia/features/personalization/state/personalization_providers.dart';
import 'package:nuvia/features/settings/alarm_sound_screen.dart';
import 'package:nuvia/features/settings/audio/sound_player.dart';
import 'package:nuvia/features/settings/data/alarm_sounds.dart';
import 'package:nuvia/features/settings/notifications_settings_screen.dart';
import 'package:nuvia/features/settings/preferences_screen.dart';
import 'package:nuvia/features/settings/privacy_screen.dart';
import 'package:nuvia/features/settings/settings_screen.dart';
import 'package:nuvia/features/settings/state/app_settings.dart';
import 'package:nuvia/features/user_management/auth_service.dart';
import 'package:nuvia/features/user_management/profile_screen.dart';

// Profile → Settings: persistence per account, the notification master
// switch, mode-aware reminders and alarm sounds, and the screens themselves.

final noon = DateTime(2026, 12, 7, 12);
final today = DateTime(2026, 12, 7);

class FakeScheduler implements ReminderScheduler {
  final Map<int, PlannedReminder> scheduled = {};
  @override
  bool get isSupported => true;
  @override
  Future<void> init() async {}
  @override
  Future<ReminderPermission> permission() async => ReminderPermission.granted;
  @override
  Future<ReminderPermission> requestPermission() async => ReminderPermission.granted;
  @override
  Future<List<PendingReminder>> pending() async =>
      [for (final r in scheduled.values) PendingReminder(r.id, r.fingerprint)];
  @override
  Future<void> schedule(PlannedReminder r) async => scheduled[r.id] = r;
  @override
  Future<void> cancel(int id) async => scheduled.remove(id);
}

/// Records what would be played instead of using the audio plugin.
class FakeSoundPlayer implements SoundPlayer {
  final played = <String>[];
  bool? lastLoop;
  double? lastVolume;
  int stops = 0;
  void Function()? _done;

  @override
  Future<void> play(AlarmSound sound, {required double volume, bool loop = false}) async {
    played.add(sound.id);
    lastLoop = loop;
    lastVolume = volume;
  }

  @override
  Future<void> setVolume(double volume) async => lastVolume = volume;
  @override
  Future<void> stop() async => stops++;
  @override
  set onComplete(void Function()? callback) => _done = callback;
  void finish() => _done?.call();
  @override
  void dispose() {}
}

Future<AuthService> signUp(ProviderContainer c, String email) async {
  final auth = c.read(authServiceProvider);
  await auth.register(email: email, password: 'Abcdef1!', profile: UserProfile.empty.copyWith(email: email));
  return auth;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  group('settings state', () {
    test('settings are saved per account and come back after signing in again', () async {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      final auth = await signUp(c, 'a@x.com');
      c.read(settingsProvider.notifier).set('weekly_summary', true);
      c.read(settingsProvider.notifier).set('metric_units', false);
      c.read(appSettingsProvider.notifier).update((s) => s.copyWith(alarmSoundId: 'warm_pulse', textScale: 1.15));

      auth.logout();
      expect(c.read(settingsProvider)['weekly_summary'], isFalse); // signed out: defaults
      expect(c.read(appSettingsProvider).alarmSoundId, kDefaultAlarmSoundId);

      await signUp(c, 'b@x.com'); // another person on the same phone
      expect(c.read(settingsProvider)['metric_units'], isTrue);
      expect(c.read(appSettingsProvider).textScale, 1.0);
      auth.logout();

      expect((await auth.login('a@x.com', 'Abcdef1!')).success, isTrue);
      expect(c.read(settingsProvider)['weekly_summary'], isTrue);
      expect(c.read(settingsProvider)['metric_units'], isFalse);
      expect(c.read(appSettingsProvider).alarmSoundId, 'warm_pulse');
      expect(c.read(appSettingsProvider).textScale, 1.15);
    });

    test('deleting the account removes its settings', () async {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      final auth = await signUp(c, 'del@x.com');
      c.read(appSettingsProvider.notifier).update((s) => s.copyWith(alarmVolume: 0.3));
      auth.deleteAccount();
      await signUp(c, 'del@x.com');
      expect(c.read(appSettingsProvider).alarmVolume, const AppSettings().alarmVolume);
    });

    test('saved data with unknown sounds or sizes falls back to defaults', () {
      final s = AppSettings.fromJson({'alarmSound': 'gone', 'childAlarmSound': 'soft_chime', 'textScale': 3, 'alarmVolume': 7});
      expect(s.alarmSoundId, kDefaultAlarmSoundId);
      expect(s.childAlarmSoundId, kDefaultChildAlarmSoundId); // a general sound is not a child sound
      expect(s.textScale, 1.0);
      expect(s.alarmVolume, 1.0);
    });

    test('Baby & Parent mode uses the child-friendly sound without touching the global one', () async {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      final auth = await signUp(c, 'p@x.com');
      c.read(appSettingsProvider.notifier).update((s) => s.copyWith(alarmSoundId: 'gentle_rise'));
      expect(c.read(childSoundsAvailableProvider), isFalse);
      expect(c.read(effectiveAlarmSoundProvider).id, 'gentle_rise');

      expect(auth.setMode(kBabyModeId), isTrue);
      expect(c.read(childSoundsAvailableProvider), isTrue);
      expect(c.read(effectiveAlarmSoundProvider).id, kDefaultChildAlarmSoundId);
      c.read(appSettingsProvider.notifier).update((s) => s.copyWith(childAlarmSoundId: 'little_birds'));
      expect(c.read(effectiveAlarmSoundProvider).id, 'little_birds');
      c.read(appSettingsProvider.notifier).update((s) => s.copyWith(useChildSounds: false));
      expect(c.read(effectiveAlarmSoundProvider).id, 'gentle_rise');
      c.read(appSettingsProvider.notifier).update((s) => s.copyWith(useChildSounds: true));

      expect(auth.setMode('student'), isTrue);
      expect(c.read(effectiveAlarmSoundProvider).id, 'gentle_rise');
      expect(c.read(appSettingsProvider).alarmSoundId, 'gentle_rise');
      expect(c.read(appSettingsProvider).childAlarmSoundId, 'little_birds'); // kept for next time
    });

    test('preview plays once, test alarm loops; stop and completion reset the state', () async {
      final fake = FakeSoundPlayer();
      final c = ProviderContainer(overrides: [soundPlayerProvider.overrideWithValue(fake)]);
      addTearDown(c.dispose);
      final playback = c.read(playbackProvider.notifier);
      final chime = alarmSoundById('soft_chime');

      await playback.preview(chime, volume: 0.5);
      expect(c.read(playbackProvider).soundId, 'soft_chime');
      expect(fake.lastLoop, isFalse);
      expect(fake.lastVolume, 0.5);
      fake.finish();
      expect(c.read(playbackProvider).isPlaying, isFalse);

      await playback.togglePreview(chime, volume: 0.5);
      await playback.togglePreview(chime, volume: 0.5); // second tap stops
      expect(c.read(playbackProvider).isPlaying, isFalse);
      expect(fake.stops, 1);

      await playback.testAlarm(chime, volume: 1, vibrate: false, duration: const Duration(milliseconds: 10));
      expect(c.read(playbackProvider).isTest, isTrue);
      expect(fake.lastLoop, isTrue);
      await Future<void>.delayed(const Duration(milliseconds: 30));
      expect(c.read(playbackProvider).isPlaying, isFalse); // stopped by itself
    });
  });

  group('reminders follow Settings and the active mode', () {
    test('the master switch cancels phone reminders and brings them back', () async {
      final fake = FakeScheduler();
      final c = ProviderContainer(overrides: [
        reminderSchedulerProvider.overrideWithValue(fake),
        clockProvider.overrideWithValue(() => noon),
      ]);
      addTearDown(c.dispose);
      await signUp(c, 'm@x.com');
      final sync = c.read(reminderSyncProvider);
      await sync.syncNow();
      expect(fake.scheduled.length, 8);

      c.read(settingsProvider.notifier).set('notifications_enabled', false);
      await sync.syncNow();
      expect(fake.scheduled, isEmpty);
      expect(c.read(alarmOnProvider), isTrue); // the alarm is separate

      c.read(settingsProvider.notifier).set('notifications_enabled', true);
      await sync.syncNow();
      expect(fake.scheduled.length, 8);
    });

    test('pre-shift nap and jet-lag reminders only while their mode is active', () async {
      final fake = FakeScheduler();
      final c = ProviderContainer(overrides: [
        reminderSchedulerProvider.overrideWithValue(fake),
        clockProvider.overrideWithValue(() => noon),
      ]);
      addTearDown(c.dispose);
      final auth = await signUp(c, 's@x.com');
      final sync = c.read(reminderSyncProvider);

      // A night shift tomorrow with "Pre-shift nap" on, and a trip in 3 days.
      c.read(modeProgramsProvider.notifier).setShift(today.add(const Duration(days: 1)), ShiftType.night);
      c.read(modeProgramsProvider.notifier).setTrip(TripPlan(
            destination: 'Tokyo',
            departure: today.add(const Duration(days: 3)),
            returnDate: today.add(const Duration(days: 9)),
            destinationOffsetMin: 540,
            homeOffsetMin: 120,
          ));
      final shift = c.read(modesProvider).firstWhere((m) => m.id == 'shift');
      final prefs = c.read(modePreferencesProvider.notifier).of(shift);
      c.read(modePreferencesProvider.notifier).save('shift', prefs.copyWith(settings: {...prefs.settings, 'Pre-shift nap': true}));

      int count(ReminderKind k) => fake.scheduled.values.where((r) => r.kind == k).length;

      await sync.syncNow(); // Student mode: neither
      expect(count(ReminderKind.preShiftNap), 0);
      expect(count(ReminderKind.jetLag), 0);

      auth.setMode('shift');
      await sync.syncNow();
      expect(count(ReminderKind.preShiftNap), 1);
      expect(count(ReminderKind.jetLag), 0);

      final travel = c.read(modesProvider).firstWhere((m) => m.id == 'travel');
      final tPrefs = c.read(modePreferencesProvider.notifier).of(travel);
      c.read(modePreferencesProvider.notifier)
          .save('travel', tPrefs.copyWith(settings: {...tPrefs.settings, 'Daily shift reminder': true}));
      await sync.syncNow(); // still Shift Worker: no jet-lag reminders yet
      expect(count(ReminderKind.jetLag), 0);

      auth.setMode('travel');
      await sync.syncNow();
      expect(count(ReminderKind.preShiftNap), 0);
      expect(count(ReminderKind.jetLag), 3);
      expect(count(ReminderKind.windDown), 8);
    });
  });

  group('Profile and Settings screens', () {
    late ProviderContainer c;
    late FakeSoundPlayer sounds;
    late GoRouter router;

    Future<void> pumpApp(WidgetTester tester, {String email = 'ui@x.com'}) async {
      tester.view.physicalSize = const Size(390, 1800) * 3;
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      sounds = FakeSoundPlayer();
      c = ProviderContainer(overrides: [soundPlayerProvider.overrideWithValue(sounds)]);
      addTearDown(c.dispose);
      // Sign up inside the test's fake clock (register waits 900 ms), so
      // Riverpod's scheduled refreshes run on the test's pumps.
      final signedUp = signUp(c, email);
      await tester.pump(const Duration(seconds: 1));
      await signedUp;
      router = GoRouter(
        initialLocation: '/home',
        routes: [
          GoRoute(path: '/home', builder: (_, __) => const Scaffold(body: Center(child: Text('home')))),
          GoRoute(path: '/profile', builder: (_, __) => const ProfileScreen()),
          GoRoute(path: '/settings', builder: (_, __) => const SettingsScreen()),
          GoRoute(path: '/settings/notifications', builder: (_, __) => const NotificationsSettingsScreen()),
          GoRoute(
            path: '/settings/notifications/sound',
            builder: (_, s) => AlarmSoundScreen(child: s.uri.queryParameters['collection'] == 'child'),
          ),
          GoRoute(path: '/settings/privacy', builder: (_, __) => const PrivacyScreen()),
          GoRoute(path: '/settings/preferences', builder: (_, __) => const PreferencesScreen()),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(UncontrolledProviderScope(
        container: c,
        child: MaterialApp.router(
          routerConfig: router,
          // No looping decorations, so frames settle.
          builder: (context, child) =>
              MediaQuery(data: MediaQuery.of(context).copyWith(disableAnimations: true), child: child!),
        ),
      ));
      router.push('/profile');
      await settle(tester);
    }

    testWidgets('Profile keeps its items and opens Settings; Settings has three categories', (tester) async {
      await pumpApp(tester);
      for (final t in ['Personal details', 'Sleep mode', 'My mattresses', 'Settings', 'Log out', 'Delete account']) {
        expect(find.text(t), findsWidgets, reason: t);
      }
      // Moved out of Profile.
      expect(find.text('Help improve NUVIA'), findsNothing);
      expect(find.text('Units'), findsNothing);

      await tester.tap(find.text('Settings'));
      await settle(tester);
      expect(find.text('Notifications & alarms'), findsOneWidget);
      expect(find.text('Privacy'), findsOneWidget);
      expect(find.text('Preferences'), findsOneWidget);

      await tester.tap(find.text('Privacy'));
      await settle(tester);
      expect(find.text('Share with my doctor'), findsOneWidget);
      await tester.tap(find.text('Share with my doctor'));
      await settle(tester);
      expect(c.read(settingsProvider)['share_doctor'], isTrue);
      await tester.tap(find.byTooltip('Back'));
      await settle(tester);
      expect(find.text('Notifications & alarms'), findsOneWidget);
      await tester.tap(find.byTooltip('Back'));
      await settle(tester);
      expect(find.text('Personal details'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Notifications & alarms: master switch, alarm sound choice and preview', (tester) async {
      await pumpApp(tester);
      router.push('/settings/notifications');
      await settle(tester);

      await tester.tap(find.text('Allow NUVIA notifications'));
      await settle(tester);
      expect(c.read(settingsProvider)['notifications_enabled'], isFalse);
      expect(find.text('All reminders and alerts are paused'), findsOneWidget);
      expect(c.read(alarmOnProvider), isTrue);

      expect(find.text('Child-friendly collection'), findsNothing); // Student mode
      await tester.tap(find.text('Alarm sound'));
      await settle(tester);
      await tester.tap(find.text('Warm pulse'));
      await settle(tester);
      expect(c.read(appSettingsProvider).alarmSoundId, 'warm_pulse');
      expect(sounds.played.last, 'warm_pulse');
      await tester.tap(find.byTooltip('Back'));
      await settle(tester);
      expect(sounds.stops, greaterThan(0)); // leaving stops the preview
      expect(find.text('Warm pulse'), findsOneWidget); // shown as the current value

      await tester.tap(find.text('Test alarm'));
      await settle(tester);
      expect(c.read(playbackProvider).isTest, isTrue);
      expect(sounds.lastLoop, isTrue);
      await tester.tap(find.text('Ringing…'));
      await settle(tester);
      expect(c.read(playbackProvider).isPlaying, isFalse);
    });

    testWidgets('Baby & Parent mode shows the child-friendly collection', (tester) async {
      await pumpApp(tester, email: 'baby@x.com');
      c.read(authServiceProvider).setMode(kBabyModeId);
      await settle(tester);
      router.push('/settings/notifications');
      await settle(tester);
      expect(find.text('Child-friendly collection'), findsOneWidget);
      expect(find.text('Quiet-hours alerts'), findsOneWidget); // the mode's own reminder
      await tester.tap(find.text('Child-friendly collection'));
      await settle(tester);
      expect(find.text('Music box'), findsOneWidget);
      await tester.tap(find.text('Little star'));
      await settle(tester);
      expect(c.read(appSettingsProvider).childAlarmSoundId, 'twinkle');
      expect(c.read(appSettingsProvider).alarmSoundId, kDefaultAlarmSoundId);
    });

    testWidgets('Preferences: units change Profile, text size and motion are saved', (tester) async {
      await pumpApp(tester);
      expect(find.text('cm'), findsOneWidget);
      router.push('/settings/preferences');
      await settle(tester);
      expect(find.text('English'), findsOneWidget);
      await tester.tap(find.text('Imperial'));
      await tester.tap(find.text('Large'));
      await tester.tap(find.text('Reduce motion'));
      await settle(tester);
      expect(c.read(settingsProvider)['metric_units'], isFalse);
      expect(c.read(appSettingsProvider).textScale, 1.15);
      expect(c.read(appSettingsProvider).reduceMotion, isTrue);
      router.pop();
      await settle(tester);
      expect(find.text('in'), findsOneWidget);
      expect(find.text('lb'), findsOneWidget);
    });
  });

  test('the app router has the Settings pages as top-level routes', () {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    final router = c.read(routerProvider);
    addTearDown(router.dispose);
    final paths = [for (final r in router.configuration.routes) if (r is GoRoute) r.path];
    expect(paths, containsAll([
      '/profile',
      '/settings',
      '/settings/notifications',
      '/settings/notifications/sound',
      '/settings/privacy',
      '/settings/preferences',
    ]));
    // Still exactly five tabs.
    final shell = router.configuration.routes.whereType<StatefulShellRoute>().single;
    expect(shell.branches.length, 5);
  });
}

Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 120));
  }
}
