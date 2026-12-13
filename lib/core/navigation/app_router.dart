import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/ai_guardians/alert_detail_screen.dart';
import '../../features/ai_guardians/insights_screen.dart';
import '../../features/ai_guardians/notifications_screen.dart';
import '../../features/doctor/doctor_chat_screen.dart';
import '../../features/doctor/doctor_dashboard_screen.dart';
import '../../features/doctor/doctor_profile_screen.dart';
import '../../features/doctor/patient_dashboard_screen.dart';
import '../../features/live_monitoring/home_screen.dart';
import '../../features/live_monitoring/live_sensors_screen.dart';
import '../../features/personalization/change_mode_screen.dart';
import '../../features/personalization/hub/mode_hub_screen.dart';
import '../../features/personalization/mode_detail_screen.dart';
import '../../features/personalization/modes_screen.dart';
import '../../features/settings/alarm_sound_screen.dart';
import '../../features/settings/notifications_settings_screen.dart';
import '../../features/settings/preferences_screen.dart';
import '../../features/settings/privacy_screen.dart';
import '../../features/settings/settings_screen.dart';
import '../../features/sleep_analytics/history_screen.dart';
import '../../features/user_management/device_setup_screen.dart';
import '../../features/user_management/forgot_password_screen.dart';
import '../../features/user_management/login_screen.dart';
import '../../features/user_management/onboarding_screen.dart';
import '../../features/user_management/profile_screen.dart';
import '../../features/user_management/register_screen.dart';
import '../../features/user_management/splash_screen.dart';
import '../api/providers.dart';
import '../models/user_profile.dart';
import 'main_shell.dart';

final routerProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: '/splash',
    redirect: (context, state) => guardRoute(ref.read(userProvider), state.matchedLocation),
    routes: [
      // ── Module 1 (full-screen flows)
      GoRoute(path: '/splash', pageBuilder: (c, s) => _fade(s, const SplashScreen())),
      GoRoute(path: '/onboarding', pageBuilder: (c, s) => _fade(s, const OnboardingScreen())),
      GoRoute(path: '/login', pageBuilder: (c, s) => _fade(s, const LoginScreen())),
      GoRoute(path: '/register', pageBuilder: (c, s) => _slideUp(s, const RegisterScreen())),
      GoRoute(path: '/forgot', pageBuilder: (c, s) => _slideUp(s, const ForgotPasswordScreen())),
      GoRoute(
        path: '/pair', // ?serial=… re-runs setup for an already-paired mattress
        pageBuilder: (c, s) => _slideUp(s, DeviceSetupScreen(serial: s.uri.queryParameters['serial'])),
      ),
      GoRoute(path: '/profile', pageBuilder: (c, s) => _slideUp(s, const ProfileScreen())),

      // ── Settings, opened from Profile (not a bottom-bar tab). Flat top-level
      //    routes like '/profile', so each page is pushed on its own above the
      //    tab shell and Back returns to the page before it.
      GoRoute(path: '/settings', pageBuilder: (c, s) => _slideUp(s, const SettingsScreen())),
      GoRoute(
        path: '/settings/notifications',
        pageBuilder: (c, s) => _slideUp(s, const NotificationsSettingsScreen()),
      ),
      GoRoute(
        path: '/settings/notifications/sound', // ?collection=child: the Baby & Parent sounds
        pageBuilder: (c, s) => _slideUp(s, AlarmSoundScreen(child: s.uri.queryParameters['collection'] == 'child')),
      ),
      GoRoute(path: '/settings/privacy', pageBuilder: (c, s) => _slideUp(s, const PrivacyScreen())),
      GoRoute(path: '/settings/preferences', pageBuilder: (c, s) => _slideUp(s, const PreferencesScreen())),

      // ── Doctor mode (full-screen dashboard, no patient bottom bar)
      GoRoute(
        path: '/doctor',
        pageBuilder: (c, s) => _fade(s, const DoctorDashboardScreen()),
        routes: [
          GoRoute(
            path: 'patient/:id',
            pageBuilder: (c, s) => _slideUp(s, PatientDashboardScreen(patientId: s.pathParameters['id']!)),
          ),
          GoRoute(
            path: 'profile',
            pageBuilder: (c, s) => _slideUp(s, const DoctorProfileScreen()),
          ),
          GoRoute(
            path: 'chat/:id',
            pageBuilder: (c, s) => _slideUp(s, DoctorChatScreen(patientId: s.pathParameters['id']!)),
          ),
        ],
      ),

      // ── Mode space: each mode's own themed home (games, stories, tips…)
      GoRoute(
        path: '/hub/:id',
        pageBuilder: (c, s) => _fade(s, ModeHubScreen(modeId: s.pathParameters['id']!)),
      ),

      // ── Module 4 · Personalization full-screen flows. They live outside the
      //    tab shell because Profile and a mode's space (pages shown above the
      //    shell) open them too: pushing a route that sits inside the shell
      //    from such a page builds a second copy of the shell and crashes with
      //    '!keyReservation.contains(key)'. As top-level routes they open the
      //    same way from every button. '/modes/change' must come before
      //    '/modes/:id' so "change" isn't read as a mode id.
      GoRoute(path: '/modes/change', pageBuilder: (c, s) => _fade(s, const ChangeModeScreen())),
      GoRoute(
        path: '/modes/:id',
        pageBuilder: (c, s) => _fade(s, ModeDetailScreen(modeId: s.pathParameters['id']!)),
      ),

      // ── Module 5 (full-screen details)
      GoRoute(path: '/notifications', pageBuilder: (c, s) => _slideUp(s, const NotificationsScreen())),
      GoRoute(
        path: '/alert/:id',
        pageBuilder: (c, s) => _slideUp(s, AlertDetailScreen(alertId: s.pathParameters['id']!)),
      ),

      // ── Main app with the animated bottom navigation
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => MainShell(shell: shell),
        branches: [
          StatefulShellBranch(routes: [
            GoRoute(path: '/home', pageBuilder: (c, s) => _fade(s, const HomeScreen())),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: '/live', pageBuilder: (c, s) => _fade(s, const LiveSensorsScreen())),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: '/history', pageBuilder: (c, s) => _fade(s, const HistoryScreen())),
          ]),
          StatefulShellBranch(routes: [
            // '/modes/change' and '/modes/:id' are top-level routes (see above).
            GoRoute(path: '/modes', pageBuilder: (c, s) => _fade(s, const ModesScreen())),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: '/insights', pageBuilder: (c, s) => _fade(s, const InsightsScreen())),
          ]),
        ],
      ),
    ],
  );
});

/// Who may open which screen (front-end guard; the API must check the same).
///
/// * Signed out → only splash, onboarding, login, register, forgot password.
/// * Doctor     → only the doctor dashboard, patient histories and profile.
///                Never Home/Live/History/Modes/AI, own alerts or pairing:
///                a doctor account has no sleep data of its own.
/// * User       → everything except the doctor area and Doctor mode.
String? guardRoute(UserProfile user, String location) {
  const public = ['/splash', '/onboarding', '/login', '/register', '/forgot'];
  bool under(String p) => location == p || location.startsWith('$p/');

  if (public.any(under)) return null;
  if (user.email.isEmpty) return '/login';

  if (user.isDoctor) {
    const allowed = ['/doctor', '/profile'];
    return allowed.any(under) ? null : '/doctor';
  }
  if (under('/doctor') || under('/hub/$kDoctorModeId')) return '/home';
  if (under('/modes/$kDoctorModeId')) return '/modes';
  return null;
}

CustomTransitionPage<void> _fade(GoRouterState s, Widget child) => CustomTransitionPage<void>(
      key: s.pageKey,
      child: child,
      transitionDuration: const Duration(milliseconds: 550),
      reverseTransitionDuration: const Duration(milliseconds: 400),
      transitionsBuilder: (context, a, sa, child) => FadeTransition(
        opacity: CurvedAnimation(parent: a, curve: Curves.easeOut),
        child: child,
      ),
    );

CustomTransitionPage<void> _slideUp(GoRouterState s, Widget child) => CustomTransitionPage<void>(
      key: s.pageKey,
      child: child,
      transitionDuration: const Duration(milliseconds: 520),
      reverseTransitionDuration: const Duration(milliseconds: 380),
      transitionsBuilder: (context, a, sa, child) {
        final curved = CurvedAnimation(parent: a, curve: Curves.easeOutCubic, reverseCurve: Curves.easeInCubic);
        return FadeTransition(
          opacity: curved,
          child: SlideTransition(
            position: Tween(begin: const Offset(0, 0.06), end: Offset.zero).animate(curved),
            child: child,
          ),
        );
      },
    );
