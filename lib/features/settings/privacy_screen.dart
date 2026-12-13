import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api/providers.dart';
import '../../core/export/csv_export.dart';
import '../../core/export/sleep_csv.dart';
import '../../core/theme/app_colors.dart';
import '../personalization/reminders/reminder_scheduler.dart';
import '../personalization/reminders/reminder_sync.dart';
import 'widgets/settings_widgets.dart';

/// Settings → Privacy. Only controls the app really has: sharing with a
/// doctor, the model-improvement choice, the data export and the phone's
/// notification permission. Everything stated here matches this version.
class PrivacyScreen extends ConsumerWidget {
  const PrivacyScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final ctrl = ref.read(settingsProvider.notifier);
    final permission = ref.watch(reminderStatusProvider).permission;

    return SettingsPage(
      title: 'Privacy',
      children: [
        const SettingsSectionLabel('Sharing'),
        SettingsGroup(children: [
          SettingsSwitchRow(
            icon: Icons.medical_services_rounded,
            color: AppColors.teal,
            title: 'Share with my doctor',
            subtitle: 'Your doctor sees the reports you send from History',
            value: settings['share_doctor'] ?? false,
            onChanged: (v) => ctrl.set('share_doctor', v),
          ),
          SettingsSwitchRow(
            icon: Icons.science_rounded,
            color: AppColors.sky,
            title: 'Help improve NUVIA',
            subtitle: 'Allow anonymised sleep data to train models',
            value: settings['improve_models'] ?? true,
            onChanged: (v) => ctrl.set('improve_models', v),
          ),
        ]),
        const SettingsNote('Linked family members and caregivers are managed per mode, in Sleep mode.'),

        const SettingsSectionLabel('What NUVIA uses'),
        const SettingsGroup(children: [
          SettingsRow(
            icon: Icons.bed_rounded,
            color: AppColors.lavender,
            title: 'Mattress sensors',
            subtitle: 'Movement, heart rate and breathing, pressure, sound events (snoring, coughing), '
                'temperature, humidity and air quality',
          ),
          SettingsRow(
            icon: Icons.person_rounded,
            color: AppColors.lilac,
            title: 'Your profile',
            subtitle: 'Name, email, birth date, gender, height and weight, nationality and phone',
          ),
          SettingsRow(
            icon: Icons.tune_rounded,
            color: AppColors.amber,
            title: 'Sleep mode details',
            subtitle: 'What you enter in your mode, such as exams, training, shifts, trips or a child profile',
          ),
        ]),
        const SettingsNote(
          'In this version your account, settings and sleep history are stored only on this phone, '
          'and sensor readings are simulated until a NUVIA mattress is connected.',
          icon: Icons.info_outline_rounded,
        ),

        const SettingsSectionLabel('Phone permissions'),
        SettingsGroup(children: [
          SettingsRow(
            icon: Icons.notifications_rounded,
            color: AppColors.amber,
            title: 'Notifications',
            subtitle: switch (permission) {
              ReminderPermission.granted => 'Allowed · for your sleep reminders',
              ReminderPermission.denied => 'Blocked · allow it in the phone\'s Settings → Apps → NUVIA',
              ReminderPermission.unknown => 'Not asked yet · NUVIA asks when you turn a reminder on',
              ReminderPermission.unsupported => 'Not used in the browser version',
            },
            onTap: () => context.push('/settings/notifications'),
            trailing: const Icon(Icons.chevron_right_rounded, color: AppColors.textLow),
          ),
        ]),
        const SettingsNote('NUVIA does not use the phone\'s microphone, camera, contacts or location. '
            'Sound is measured by the microphone inside the mattress.'),

        const SettingsSectionLabel('Your data'),
        SettingsGroup(children: [
          SettingsNavRow(
            icon: Icons.download_rounded,
            color: AppColors.mint,
            title: 'Download my data',
            subtitle: 'All sleep sessions as a CSV file',
            onTap: () => showCsvSheet(
              context,
              fileName: csvFileName('all-sessions'),
              csv: SleepCsv.summary(ref.read(historyProvider)),
            ),
          ),
        ]),
        const SettingsNote(
          'To erase everything, use Delete account at the bottom of Profile. It removes your profile, '
          'mattresses, settings and sleep history from this phone.',
          icon: Icons.delete_outline_rounded,
        ),
      ],
    );
  }
}
