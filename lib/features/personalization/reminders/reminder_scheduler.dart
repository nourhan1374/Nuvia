import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'reminder_planner.dart';

/// Whether NUVIA may show notifications on this device.
enum ReminderPermission { granted, denied, unknown, unsupported }

/// A notification that is already scheduled on the device.
class PendingReminder {
  const PendingReminder(this.id, this.fingerprint);
  final int id;
  final String? fingerprint;
}

/// What the reminder sync needs from the device. The real one uses
/// flutter_local_notifications; tests use a fake; web and desktop use
/// [UnsupportedReminderScheduler].
abstract class ReminderScheduler {
  bool get isSupported;
  Future<void> init();
  Future<ReminderPermission> permission();
  Future<ReminderPermission> requestPermission();
  Future<List<PendingReminder>> pending();
  Future<void> schedule(PlannedReminder reminder);
  Future<void> cancel(int id);
}

/// Platforms without local notifications in this app (web, desktop, tests).
class UnsupportedReminderScheduler implements ReminderScheduler {
  const UnsupportedReminderScheduler();
  @override
  bool get isSupported => false;
  @override
  Future<void> init() async {}
  @override
  Future<ReminderPermission> permission() async => ReminderPermission.unsupported;
  @override
  Future<ReminderPermission> requestPermission() async => ReminderPermission.unsupported;
  @override
  Future<List<PendingReminder>> pending() async => const [];
  @override
  Future<void> schedule(PlannedReminder reminder) async {}
  @override
  Future<void> cancel(int id) async {}
}

/// Android (and iOS) local notifications, scheduled by the operating system so
/// they fire even when the app is closed. No backend is involved.
class LocalNotificationScheduler implements ReminderScheduler {
  final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();
  bool _ready = false;

  static const _channelId = 'nuvia_reminders';
  static const _details = NotificationDetails(
    android: AndroidNotificationDetails(
      _channelId,
      'Sleep reminders',
      channelDescription: 'Wind-down, jet-lag and pre-shift nap reminders from your sleep mode',
      importance: Importance.defaultImportance,
      priority: Priority.defaultPriority,
    ),
    iOS: DarwinNotificationDetails(),
  );

  AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();

  @override
  bool get isSupported => true;

  @override
  Future<void> init() async {
    if (_ready) return;
    tzdata.initializeTimeZones();
    await _plugin.initialize(const InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      // Ask on iOS only when the user turns reminders on (see requestPermission).
      iOS: DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
      ),
    ));
    _ready = true;
  }

  @override
  Future<ReminderPermission> permission() async {
    await init();
    final android = _android;
    if (android == null) return ReminderPermission.unknown;
    final enabled = await android.areNotificationsEnabled();
    return enabled == true ? ReminderPermission.granted : ReminderPermission.denied;
  }

  @override
  Future<ReminderPermission> requestPermission() async {
    await init();
    final android = _android;
    if (android != null) {
      final ok = await android.requestNotificationsPermission();
      return ok == true ? ReminderPermission.granted : ReminderPermission.denied;
    }
    final ios = _plugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();
    final ok = await ios?.requestPermissions(alert: true, sound: true);
    return ok == true ? ReminderPermission.granted : ReminderPermission.denied;
  }

  @override
  Future<List<PendingReminder>> pending() async {
    await init();
    final list = await _plugin.pendingNotificationRequests();
    return [for (final p in list) PendingReminder(p.id, p.payload)];
  }

  @override
  Future<void> schedule(PlannedReminder r) async {
    await init();
    // The local time is turned into an exact instant (UTC), so no device
    // time-zone database lookup is needed; the sync reschedules when the
    // offset changes.
    await _plugin.zonedSchedule(
      r.id,
      r.title,
      r.body,
      tz.TZDateTime.from(r.at, tz.UTC),
      _details,
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
      payload: r.fingerprint,
    );
  }

  @override
  Future<void> cancel(int id) async {
    await init();
    await _plugin.cancel(id);
  }
}
