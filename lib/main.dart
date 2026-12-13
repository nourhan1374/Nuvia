import 'package:material_ui/material_ui.dart';
import 'package:flutter/foundation.dart' show kIsWeb, defaultTargetPlatform, TargetPlatform;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/api/providers.dart';
import 'core/navigation/app_router.dart';
import 'core/theme/app_colors.dart';
import 'core/theme/app_theme.dart';
import 'features/personalization/reminders/reminder_scheduler.dart';
import 'features/personalization/reminders/reminder_sync.dart';
import 'features/settings/state/app_settings.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
    statusBarBrightness: Brightness.dark,
    systemNavigationBarColor: AppColors.bgDeep, // the app's darkest sky blue
    systemNavigationBarIconBrightness: Brightness.light,
  ));
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  runApp(ProviderScope(
    overrides: [
      prefsProvider.overrideWithValue(prefs),
      // Real local notifications on phones; web and desktop keep the no-op scheduler.
      if (!kIsWeb && (defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS))
        reminderSchedulerProvider.overrideWithValue(LocalNotificationScheduler()),
    ],
    child: const NuviaApp(),
  ));
}

class NuviaApp extends ConsumerWidget {
  const NuviaApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);
    final display = ref.watch(appSettingsProvider.select((s) => (s.textScale, s.reduceMotion)));
    return MaterialApp.router(
      title: 'NUVIA',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.dark,
      routerConfig: router,
      // Settings → Preferences: text size on top of the phone's own setting,
      // and "Reduce motion" on top of the phone's accessibility setting.
      builder: (context, child) {
        final mq = MediaQuery.of(context);
        final (scale, reduceMotion) = display;
        return MediaQuery(
          data: mq.copyWith(
            textScaler: scale == 1.0 ? mq.textScaler : TextScaler.linear(mq.textScaler.scale(1) * scale),
            disableAnimations: mq.disableAnimations || reduceMotion,
          ),
          child: child ?? const SizedBox.shrink(),
        );
      },
    );
  }
}
