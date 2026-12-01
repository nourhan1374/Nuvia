import 'package:flutter/foundation.dart';

import '../../../core/models/sleep_mode.dart';

/// What a user chose for one mode: their goal and the mode's own toggles.
/// Kept per mode so switching back restores the previous choices.
@immutable
class ModePreferences {
  const ModePreferences({required this.goalHours, required this.settings});

  /// Defaults for a mode the user has never configured: the mode's default
  /// goal, its first setting on, plus accessibility settings (e.g. Elderly
  /// "Large text"). Anything that shares data stays off until chosen.
  factory ModePreferences.defaultsFor(SleepMode mode) => ModePreferences(
        goalHours: mode.defaultGoalHours,
        settings: {
          for (var i = 0; i < mode.settings.length; i++)
            mode.settings[i]: i == 0 || onByDefault.contains(mode.settings[i]),
        },
      );

  /// Settings that start switched on for everyone.
  static const onByDefault = {'Large text'};

  final double goalHours;
  final Map<String, bool> settings;

  int get enabledCount => settings.values.where((v) => v).length;

  ModePreferences copyWith({double? goalHours, Map<String, bool>? settings}) => ModePreferences(
        goalHours: goalHours ?? this.goalHours,
        settings: settings ?? this.settings,
      );

  @override
  bool operator ==(Object other) =>
      other is ModePreferences && other.goalHours == goalHours && mapEquals(other.settings, settings);

  @override
  int get hashCode => Object.hash(goalHours, Object.hashAllUnordered(settings.entries.map((e) => '${e.key}=${e.value}')));
}

/// The nightly routine around the schedule (not tied to one mode).
@immutable
class SleepRoutine {
  const SleepRoutine({
    this.autoTrack = true,
    this.smartWake = true,
    this.smartWakeWindowMin = 20,
    this.quietAfterBedtime = false,
    this.windDownLeadMin = 30,
  });

  static const smartWakeOptions = [10, 20, 30];
  static const windDownOptions = [15, 30, 45, 60];

  /// Start a session automatically when the FSR sensors show you lie down.
  final bool autoTrack;

  /// Ring during light sleep inside the window before the alarm.
  final bool smartWake;
  final int smartWakeWindowMin;

  /// Silence phone notifications after bedtime.
  final bool quietAfterBedtime;

  /// How long before bedtime the wind-down reminder fires.
  final int windDownLeadMin;

  SleepRoutine copyWith({
    bool? autoTrack,
    bool? smartWake,
    int? smartWakeWindowMin,
    bool? quietAfterBedtime,
    int? windDownLeadMin,
  }) =>
      SleepRoutine(
        autoTrack: autoTrack ?? this.autoTrack,
        smartWake: smartWake ?? this.smartWake,
        smartWakeWindowMin: smartWakeWindowMin ?? this.smartWakeWindowMin,
        quietAfterBedtime: quietAfterBedtime ?? this.quietAfterBedtime,
        windDownLeadMin: windDownLeadMin ?? this.windDownLeadMin,
      );

  @override
  bool operator ==(Object other) =>
      other is SleepRoutine &&
      other.autoTrack == autoTrack &&
      other.smartWake == smartWake &&
      other.smartWakeWindowMin == smartWakeWindowMin &&
      other.quietAfterBedtime == quietAfterBedtime &&
      other.windDownLeadMin == windDownLeadMin;

  @override
  int get hashCode => Object.hash(autoTrack, smartWake, smartWakeWindowMin, quietAfterBedtime, windDownLeadMin);
}

/// Someone linked to a care mode (family member, second parent, dependent).
/// Sharing always needs the other person's consent, so new invites start pending.
@immutable
class CareContact {
  const CareContact({
    required this.id,
    required this.name,
    required this.relation,
    required this.access,
    this.consented = false,
  });

  final String id;
  final String name;
  final String relation;
  final CareAccess access;
  final bool consented;

  String get initial => name.trim().isEmpty ? '?' : name.trim()[0].toUpperCase();

  CareContact copyWith({CareAccess? access, bool? consented}) => CareContact(
        id: id,
        name: name,
        relation: relation,
        access: access ?? this.access,
        consented: consented ?? this.consented,
      );
}

/// What a linked person can see.
enum CareAccess {
  alertsOnly('Alerts only'),
  summary('Nightly summary · Alerts'),
  full('Full view · Vitals · Alerts');

  const CareAccess(this.label);
  final String label;
}
