import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api/providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import '../personalization/reminders/reminder_scheduler.dart';
import '../personalization/reminders/reminder_sync.dart';
import '../personalization/state/personalization_providers.dart';
import '../personalization/state/providers/shared_providers.dart';
import 'audio/sound_player.dart';
import 'data/alarm_sounds.dart';
import 'data/mode_notifications.dart';
import 'state/app_settings.dart';
import 'widgets/settings_widgets.dart';

/// Settings → Notifications & alarms.
///
/// Notifications (phone reminders and alerts) and the wake-up alarm are kept
/// apart: turning notifications off does not turn the alarm off.
class NotificationsSettingsScreen extends ConsumerWidget {
  const NotificationsSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final settingsCtrl = ref.read(settingsProvider.notifier);
    final allowed = settings['notifications_enabled'] ?? true;
    final status = ref.watch(reminderStatusProvider);
    final mode = ref.watch(activeModeProvider);
    final schedule = ref.watch(scheduleProvider);
    final windDown = ref.watch(windDownStartProvider);
    final bedtimeOn = ref.watch(bedtimeReminderOnProvider);
    final modeItems = kModeNotifications[mode.id] ?? const <ModeNotification>[];
    final modePrefs = ref.watch(modePrefsProvider(mode.id));

    void setModeSetting(String key, bool value) {
      final prefs = ref.read(modePrefsProvider(mode.id));
      ref.read(modePreferencesProvider.notifier).save(mode.id, prefs.copyWith(settings: {...prefs.settings, key: value}));
    }

    void askPermissionIfNeeded(bool turningOn) {
      if (turningOn && ref.read(reminderStatusProvider).permission != ReminderPermission.granted) {
        ref.read(reminderSyncProvider).requestPermission();
      }
    }

    return SettingsPage(
      title: 'Notifications & alarms',
      stopSoundsOnExit: true,
      children: [
        // ── Master switch and the phone's own permission
        const SettingsSectionLabel('Notifications'),
        SettingsGroup(children: [
          SettingsSwitchRow(
            icon: Icons.notifications_rounded,
            color: AppColors.amber,
            title: 'Allow NUVIA notifications',
            subtitle: allowed ? 'Reminders and alerts you choose below' : 'All reminders and alerts are paused',
            value: allowed,
            onChanged: (v) {
              settingsCtrl.set('notifications_enabled', v);
              askPermissionIfNeeded(v);
            },
          ),
          _PermissionRow(status: status),
        ]),
        if (!allowed)
          const SettingsNote('Your choices below are kept and come back when you turn notifications on. The alarm is set separately.',
              icon: Icons.info_outline_rounded),

        // ── Everyday sleep reminders (same switch as Home and the Routine card)
        const SettingsSectionLabel('Sleep reminders'),
        SettingsGroup(children: [
          SettingsSwitchRow(
            icon: Icons.bedtime_rounded,
            color: AppColors.lilac,
            title: 'Bedtime & wind-down',
            tag: NotificationDelivery.phone.label,
            subtitle: 'At ${tod(windDown)}, before bed at ${tod(schedule.bedtime)}',
            value: bedtimeOn,
            enabled: allowed,
            onChanged: (v) {
              ref.read(bedtimeReminderOnProvider.notifier).state = v;
              askPermissionIfNeeded(v);
            },
          ),
        ]),

        // ── Reminders of the active mode only (they change with the mode)
        SettingsSectionLabel('${mode.name} mode'),
        if (modeItems.isEmpty)
          const SettingsNote('This mode has no reminders of its own.')
        else
          SettingsGroup(children: [
            for (final item in modeItems)
              SettingsSwitchRow(
                icon: item.delivery == NotificationDelivery.phone ? Icons.notifications_active_rounded : mode.icon,
                color: mode.colors.first,
                title: item.key,
                tag: item.delivery.label,
                subtitle: item.description,
                value: modePrefs.isOn(item.key),
                enabled: allowed || item.delivery == NotificationDelivery.inApp,
                onChanged: (v) {
                  setModeSetting(item.key, v);
                  if (item.delivery == NotificationDelivery.phone) askPermissionIfNeeded(v);
                },
              ),
          ]),
        const SettingsNote('Switch modes in Profile → Sleep mode; this list follows the active mode.'),

        // ── Alerts and summaries
        const SettingsSectionLabel('Alerts & summaries'),
        SettingsGroup(children: [
          SettingsSwitchRow(
            icon: Icons.shield_rounded,
            color: AppColors.coral,
            title: 'Guardian alerts',
            subtitle: 'Unusual patterns during the night',
            value: settings['guardian_alerts'] ?? true,
            enabled: allowed,
            onChanged: (v) => settingsCtrl.set('guardian_alerts', v),
          ),
          SettingsSwitchRow(
            icon: Icons.wb_twilight_rounded,
            color: AppColors.amber,
            title: 'Morning report',
            subtitle: 'Your sleep summary when you wake',
            value: settings['morning_report'] ?? true,
            enabled: allowed,
            onChanged: (v) => settingsCtrl.set('morning_report', v),
          ),
          SettingsSwitchRow(
            icon: Icons.calendar_month_rounded,
            color: AppColors.sky,
            title: 'Weekly summary',
            subtitle: 'Trends every Sunday',
            value: settings['weekly_summary'] ?? false,
            enabled: allowed,
            onChanged: (v) => settingsCtrl.set('weekly_summary', v),
          ),
        ]),
        const SettingsNote('Saved now; delivered as phone notifications once the NUVIA server is connected.'),

        const _AlarmSection(),
      ],
    );
  }
}

/// Whether the phone lets NUVIA notify, with a way to ask.
class _PermissionRow extends ConsumerWidget {
  const _PermissionRow({required this.status});
  final ReminderStatus status;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (String text, Color color, bool canAsk) = switch (status.permission) {
      ReminderPermission.granted => ('Allowed on this phone', AppColors.mint, false),
      ReminderPermission.denied => ('Blocked — tap to allow, or enable NUVIA in the phone\'s Settings', AppColors.coral, true),
      ReminderPermission.unknown => ('Not asked yet — tap to allow', AppColors.amber, true),
      ReminderPermission.unsupported => ('Phone notifications work in the Android and iOS app', AppColors.textLow, false),
    };
    return SettingsRow(
      icon: Icons.phone_android_rounded,
      color: color,
      title: 'Phone permission',
      subtitle: text,
      onTap: canAsk
          ? () async {
              final result = await ref.read(reminderSyncProvider).requestPermission();
              if (!context.mounted) return;
              showNuviaSnack(
                context,
                result == ReminderPermission.granted
                    ? 'Notifications allowed'
                    : 'Still blocked. Open the phone\'s Settings → Apps → NUVIA → Notifications.',
                icon: result == ReminderPermission.granted ? Icons.check_circle_rounded : Icons.info_rounded,
              );
            }
          : null,
      trailing: canAsk ? Text('Allow', style: AppText.body(13, color: AppColors.lavender, weight: FontWeight.w700)) : null,
    );
  }
}

class _AlarmSection extends ConsumerWidget {
  const _AlarmSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final alarmOn = ref.watch(alarmOnProvider);
    final wake = ref.watch(scheduleProvider).wake;
    final app = ref.watch(appSettingsProvider);
    final appCtrl = ref.read(appSettingsProvider.notifier);
    final childAvailable = ref.watch(childSoundsAvailableProvider);
    final effective = ref.watch(effectiveAlarmSoundProvider);
    final playback = ref.watch(playbackProvider);
    final player = ref.read(playbackProvider.notifier);
    final testing = playback.isTest;

    Future<void> runTest() async {
      if (testing) return player.stop();
      try {
        await player.testAlarm(effective, volume: app.alarmVolume, vibrate: app.alarmVibrate);
      } catch (_) {
        if (context.mounted) showNuviaSnack(context, 'Couldn\'t play the sound on this device', icon: Icons.error_rounded);
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SettingsSectionLabel('Alarm'),
        SettingsGroup(children: [
          SettingsSwitchRow(
            icon: Icons.alarm_rounded,
            color: AppColors.amber,
            title: 'Wake-up alarm',
            subtitle: alarmOn ? 'Wake at ${tod(wake)}' : 'Off',
            value: alarmOn,
            onChanged: (v) => ref.read(alarmOnProvider.notifier).state = v,
          ),
          SettingsNavRow(
            icon: Icons.music_note_rounded,
            color: AppColors.lavender,
            title: 'Alarm sound',
            value: alarmSoundById(app.alarmSoundId).name,
            onTap: () => context.push('/settings/notifications/sound'),
          ),
          if (childAvailable) ...[
            SettingsSwitchRow(
              icon: Icons.child_care_rounded,
              color: AppColors.pink,
              title: 'Child-friendly sound',
              subtitle: 'Used while Baby & Parent mode is on',
              value: app.useChildSounds,
              onChanged: (v) => appCtrl.update((s) => s.copyWith(useChildSounds: v)),
            ),
            SettingsNavRow(
              icon: Icons.toys_rounded,
              color: AppColors.pink,
              title: 'Child-friendly collection',
              value: alarmSoundById(app.childAlarmSoundId, collection: kChildAlarmSounds).name,
              enabled: app.useChildSounds,
              onTap: () => context.push('/settings/notifications/sound?collection=child'),
            ),
          ],
          _VolumeRow(volume: app.alarmVolume),
          SettingsSwitchRow(
            icon: Icons.vibration_rounded,
            color: AppColors.sky,
            title: 'Vibrate',
            value: app.alarmVibrate,
            onChanged: (v) => appCtrl.update((s) => s.copyWith(alarmVibrate: v)),
          ),
          SettingsRow(
            icon: testing ? Icons.stop_rounded : Icons.play_arrow_rounded,
            color: AppColors.mint,
            title: testing ? 'Ringing…' : 'Test alarm',
            subtitle: '${effective.name} · ${(app.alarmVolume * 100).round()}%${app.alarmVibrate ? ' · vibrate' : ''}',
            onTap: runTest,
            trailing: Text(testing ? 'Stop' : 'Test',
                style: AppText.body(13, color: AppColors.lavender, weight: FontWeight.w700)),
          ),
        ]),
        const SettingsNote(
          'NUVIA saves your alarm and you can test it here. Ringing at wake-up time while the app is closed '
          'is not connected yet, so keep a backup alarm in your phone\'s clock app.',
          icon: Icons.info_outline_rounded,
        ),
      ],
    );
  }
}

class _VolumeRow extends ConsumerWidget {
  const _VolumeRow({required this.volume});
  final double volume;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 6, 14, 2),
      child: Row(
        children: [
          const IconBubble(Icons.volume_up_rounded, color: AppColors.violet, size: 34),
          const SizedBox(width: 14),
          Text('Volume', style: AppText.body(14.5, color: AppColors.textHi, weight: FontWeight.w700)),
          Expanded(
            child: Slider(
              value: volume,
              divisions: 10,
              label: '${(volume * 100).round()}%',
              onChanged: (v) {
                ref.read(appSettingsProvider.notifier).update((s) => s.copyWith(alarmVolume: v));
                ref.read(playbackProvider.notifier).setVolume(v); // a playing preview follows the slider
              },
            ),
          ),
          SizedBox(
            width: 40,
            child: Text('${(volume * 100).round()}%',
                textAlign: TextAlign.right, style: AppText.body(12.5, weight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }
}
