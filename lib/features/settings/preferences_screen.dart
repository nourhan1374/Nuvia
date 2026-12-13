import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api/providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/glass_card.dart';
import 'state/app_settings.dart';
import 'widgets/settings_widgets.dart';

/// Settings → Preferences: units, text size and motion. Each one changes the
/// app right away and is saved with the account.
class PreferencesScreen extends ConsumerWidget {
  const PreferencesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final metric = ref.watch(settingsProvider)['metric_units'] ?? true;
    final app = ref.watch(appSettingsProvider);
    final appCtrl = ref.read(appSettingsProvider.notifier);
    final schedule = ref.watch(scheduleProvider);
    final scaleIndex = AppSettings.textScaleOptions.indexOf(app.textScale);

    return SettingsPage(
      title: 'Preferences',
      children: [
        const SettingsSectionLabel('Units'),
        GlassCard(
          radius: 20,
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SegmentedPill(
                options: const ['Metric', 'Imperial'],
                index: metric ? 0 : 1,
                onChanged: (i) => ref.read(settingsProvider.notifier).set('metric_units', i == 0),
              ),
              const SizedBox(height: 10),
              Text(metric ? 'Height in cm, weight in kg' : 'Height in inches, weight in pounds',
                  style: AppText.body(12.5)),
            ],
          ),
        ),
        const SettingsNote('Applies to your body measurements in Profile. Sensor readings keep their scientific units.'),

        const SettingsSectionLabel('Text size'),
        GlassCard(
          radius: 20,
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SegmentedPill(
                options: AppSettings.textScaleLabels,
                index: scaleIndex < 0 ? 1 : scaleIndex,
                onChanged: (i) => appCtrl.update((s) => s.copyWith(textScale: AppSettings.textScaleOptions[i])),
              ),
              const SizedBox(height: 12),
              Text('Tonight: bed at ${tod(schedule.bedtime)}, wake at ${tod(schedule.wake)}.', style: AppText.body(14, color: AppColors.textHi)),
              const SizedBox(height: 2),
              Text('Text across NUVIA uses this size, on top of your phone\'s setting.', style: AppText.body(12.5)),
            ],
          ),
        ),

        const SettingsSectionLabel('Accessibility'),
        SettingsGroup(children: [
          SettingsSwitchRow(
            icon: Icons.motion_photos_off_rounded,
            color: AppColors.sky,
            title: 'Reduce motion',
            subtitle: 'Stops the moving sky, glows and entrance animations',
            value: app.reduceMotion,
            onChanged: (v) => appCtrl.update((s) => s.copyWith(reduceMotion: v)),
          ),
        ]),

        const SettingsSectionLabel('Language'),
        const SettingsGroup(children: [
          SettingsRow(
            icon: Icons.translate_rounded,
            color: AppColors.lilac,
            title: 'English',
            subtitle: 'NUVIA is available in English only for now',
          ),
        ]),
      ],
    );
  }
}
