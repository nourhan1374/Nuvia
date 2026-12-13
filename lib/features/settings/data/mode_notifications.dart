/// How a notification reaches the user.
enum NotificationDelivery {
  /// A local notification scheduled on the phone (fires with the app closed).
  phone('Phone'),

  /// Shown inside NUVIA (cards, tips, notices on the mode's screens).
  inApp('In app');

  const NotificationDelivery(this.label);
  final String label;
}

/// One of a mode's own settings that is a reminder or alert. The [key] is the
/// setting's name in `SleepMode.settings`, so Settings and the mode's own
/// settings page switch the very same value (one source of truth).
class ModeNotification {
  const ModeNotification(this.key, this.description, this.delivery);
  final String key;
  final String description;
  final NotificationDelivery delivery;
}

/// Reminder and alert settings per mode, limited to what each mode actually
/// does today. Mode settings that are not notifications (e.g. "Large text",
/// "Auto-detect time zone") are left on the mode's own page.
const kModeNotifications = <String, List<ModeNotification>>{
  'student': [
    ModeNotification('Screen-time reminder', 'Tip to put screens away on late nights', NotificationDelivery.inApp),
  ],
  'athlete': [
    ModeNotification('Recovery alerts', 'When recovery drops below your baseline', NotificationDelivery.inApp),
    ModeNotification('Post-workout wind down', 'Wind-down tip after a training day', NotificationDelivery.inApp),
  ],
  'shift': [
    ModeNotification('Pre-shift nap', '15 minutes before the nap before each night shift', NotificationDelivery.phone),
    ModeNotification('Blackout reminder', 'Darken the room before day sleep', NotificationDelivery.inApp),
  ],
  'travel': [
    ModeNotification('Daily shift reminder', '2 hours before each shifted bedtime of your trip plan', NotificationDelivery.phone),
  ],
  'couple': [
    ModeNotification('Partner disturbance insights', 'Nights when the other side woke you', NotificationDelivery.inApp),
  ],
  'elderly': [
    ModeNotification('Notify family on long bed exit', 'Your family is told if you are not back in time', NotificationDelivery.inApp),
  ],
  'baby': [
    ModeNotification('Quiet-hours alerts', "Your child's wakings and bed exits in quiet hours", NotificationDelivery.inApp),
  ],
  'caretaker': [
    ModeNotification('Critical alerts only', 'Only urgent notices about the people you care for', NotificationDelivery.inApp),
    ModeNotification('Daily digest', 'One summary a day', NotificationDelivery.inApp),
  ],
};
