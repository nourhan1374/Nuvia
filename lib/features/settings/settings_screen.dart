import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api/providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import 'state/app_settings.dart';
import 'widgets/settings_widgets.dart';

/// Settings overview (Profile → Settings): three categories, each its own page.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final alarmOn = ref.watch(alarmOnProvider);
    final wake = ref.watch(scheduleProvider).wake;
    final sound = ref.watch(effectiveAlarmSoundProvider);
    final app = ref.watch(appSettingsProvider);
    final metric = settings['metric_units'] ?? true;

    final notifSummary = [
      (settings['notifications_enabled'] ?? true) ? 'Notifications on' : 'Notifications off',
      alarmOn ? 'Alarm ${tod(wake)} · ${sound.name}' : 'Alarm off',
    ].join(' · ');
    final textLabel = AppSettings.textScaleLabels[AppSettings.textScaleOptions.indexOf(app.textScale)];

    return SettingsPage(
      title: 'Settings',
      children: [
        const SizedBox(height: 14),
        SettingsGroup(children: [
          SettingsNavRow(
            icon: Icons.notifications_active_rounded,
            color: AppColors.amber,
            title: 'Notifications & alarms',
            subtitle: notifSummary,
            onTap: () => context.push('/settings/notifications'),
          ),
          SettingsNavRow(
            icon: Icons.lock_rounded,
            color: AppColors.teal,
            title: 'Privacy',
            subtitle: 'Sharing, permissions and your data',
            onTap: () => context.push('/settings/privacy'),
          ),
          SettingsNavRow(
            icon: Icons.tune_rounded,
            color: AppColors.lavender,
            title: 'Preferences',
            subtitle: '${metric ? 'Metric' : 'Imperial'} · $textLabel text${app.reduceMotion ? ' · Reduced motion' : ''}',
            onTap: () => context.push('/settings/preferences'),
          ),
        ]),
        const SizedBox(height: 28),
        Center(child: Text('NUVIA 0.6.0 · Not a medical device', style: AppText.body(12, color: AppColors.textLow))),
      ],
    );
  }
}
