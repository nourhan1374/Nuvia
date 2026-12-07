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

  /// True when [key] is switched on (unknown keys count as off).
  bool isOn(String key) => settings[key] ?? false;

  Map<String, Object?> toJson() => {'goalHours': goalHours, 'settings': settings};

  /// Reads saved preferences for [mode]. Settings the mode no longer has are
  /// dropped and new ones get their defaults, so an app update never breaks
  /// what was saved.
  static ModePreferences fromJson(Map<String, dynamic> j, SleepMode mode) {
    final defaults = ModePreferences.defaultsFor(mode);
    final saved = (j['settings'] as Map?)?.cast<String, dynamic>() ?? const {};
    return ModePreferences(
      goalHours: (j['goalHours'] as num?)?.toDouble() ?? defaults.goalHours,
      settings: {
        for (final key in mode.settings) key: saved[key] is bool ? saved[key] as bool : defaults.settings[key] ?? false,
      },
    );
  }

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

  Map<String, Object?> toJson() => {
        'autoTrack': autoTrack,
        'smartWake': smartWake,
        'smartWakeWindowMin': smartWakeWindowMin,
        'quietAfterBedtime': quietAfterBedtime,
        'windDownLeadMin': windDownLeadMin,
      };

  static SleepRoutine fromJson(Map<String, dynamic> j) {
    const d = SleepRoutine();
    int pick(Object? v, List<int> allowed, int fallback) => v is num && allowed.contains(v.toInt()) ? v.toInt() : fallback;
    return SleepRoutine(
      autoTrack: j['autoTrack'] as bool? ?? d.autoTrack,
      smartWake: j['smartWake'] as bool? ?? d.smartWake,
      smartWakeWindowMin: pick(j['smartWakeWindowMin'], smartWakeOptions, d.smartWakeWindowMin),
      quietAfterBedtime: j['quietAfterBedtime'] as bool? ?? d.quietAfterBedtime,
      windDownLeadMin: pick(j['windDownLeadMin'], windDownOptions, d.windDownLeadMin),
    );
  }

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
    this.notices = const {},
  });

  final String id;
  final String name;
  final String relation;
  final CareAccess access;
  final bool consented;

  /// Which notifications this person receives (UR10).
  final Set<CareNotice> notices;

  String get initial => name.trim().isEmpty ? '?' : name.trim()[0].toUpperCase();

  bool receives(CareNotice n) => consented && notices.contains(n);

  CareContact copyWith({CareAccess? access, bool? consented, Set<CareNotice>? notices}) => CareContact(
        id: id,
        name: name,
        relation: relation,
        access: access ?? this.access,
        consented: consented ?? this.consented,
        notices: notices ?? this.notices,
      );

  Map<String, Object?> toJson() => {
        'id': id,
        'name': name,
        'relation': relation,
        'access': access.name,
        'consented': consented,
        'notices': [for (final n in notices) n.name],
      };

  static CareContact? fromJson(Map<String, dynamic> j) {
    final id = j['id'];
    if (id is! String) return null;
    return CareContact(
      id: id,
      name: j['name'] as String? ?? '',
      relation: j['relation'] as String? ?? '',
      access: CareAccess.values.firstWhere((a) => a.name == j['access'], orElse: () => CareAccess.alertsOnly),
      consented: j['consented'] as bool? ?? false,
      notices: {
        for (final n in (j['notices'] as List? ?? const []))
          for (final v in CareNotice.values)
            if (v.name == n) v,
      },
    );
  }
}

/// A notification a linked person can choose to receive.
enum CareNotice {
  bedExit('Bed exits at night'),
  noReturn("Didn't return to bed in time"),
  unusualActivity('Unusual night-time activity'),
  wakings('Night wakings'),
  attention('Attention alerts'),
  highPriority('High Priority alerts');

  const CareNotice(this.label);
  final String label;

  /// What each care mode can send. Caregivers get occupancy, bed exits and
  /// alerts only, never vitals (CR02, CR03); Baby & Parent sends wakings and
  /// bed exits (MR28, CR04).
  static List<CareNotice> forMode(String modeId) => switch (modeId) {
        'elderly' => const [bedExit, noReturn, unusualActivity, attention, highPriority],
        'baby' => const [wakings, bedExit],
        'caretaker' => const [bedExit, noReturn, attention, highPriority],
        _ => const [attention, highPriority],
      };

  /// Sensible starting choice for a new invite.
  static Set<CareNotice> defaultsFor(String modeId) => switch (modeId) {
        'elderly' => const {noReturn, unusualActivity, highPriority},
        'baby' => const {wakings, bedExit},
        'caretaker' => const {noReturn, highPriority},
        _ => const {highPriority},
      };
}

/// What a linked person can see.
enum CareAccess {
  alertsOnly('Alerts only'),
  summary('Summary · Occupancy · Bed exits · Alerts'),
  full('Full child view · Vitals · Alerts');

  const CareAccess(this.label);
  final String label;

  /// Levels a person may get in [modeId]. A caregiver sees a limited summary
  /// (occupancy, bed exits, alerts) and never full physiological data (CR03);
  /// only a second parent in Baby & Parent may get the full child view.
  static List<CareAccess> allowedFor(String modeId) =>
      modeId == 'baby' ? CareAccess.values : const [CareAccess.alertsOnly, CareAccess.summary];

  /// [wanted] if allowed in [modeId], otherwise the closest allowed level.
  static CareAccess clampFor(String modeId, CareAccess wanted) =>
      allowedFor(modeId).contains(wanted) ? wanted : CareAccess.summary;
}
