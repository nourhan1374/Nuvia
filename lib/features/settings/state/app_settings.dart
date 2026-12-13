import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/account_store.dart';
import '../../../core/api/providers.dart';
import '../data/alarm_sounds.dart';

/// Alarm sound and display preferences of the signed-in account.
///
/// The on/off alarm itself stays in `alarmOnProvider` (Home, the Routine card
/// and Settings all switch the same value), and on/off notification settings
/// stay in `settingsProvider`. This holds what those don't: which sound, how
/// loud, vibration, text size and motion.
@immutable
class AppSettings {
  const AppSettings({
    this.alarmSoundId = kDefaultAlarmSoundId,
    this.childAlarmSoundId = kDefaultChildAlarmSoundId,
    this.useChildSounds = true,
    this.alarmVolume = 0.8,
    this.alarmVibrate = true,
    this.textScale = 1.0,
    this.reduceMotion = false,
  });

  /// Global alarm sound (every mode). Switching modes never changes it.
  final String alarmSoundId;

  /// Sound used instead while Baby & Parent mode is active and [useChildSounds] is on.
  final String childAlarmSoundId;
  final bool useChildSounds;

  /// 0–1, used for previews and the alarm.
  final double alarmVolume;
  final bool alarmVibrate;

  /// Multiplies the phone's own text size (see [textScaleOptions]).
  final double textScale;

  /// Stops decorative and entrance animations, on top of the phone's setting.
  final bool reduceMotion;

  static const textScaleOptions = <double>[0.9, 1.0, 1.15, 1.3];
  static const textScaleLabels = <String>['Small', 'Default', 'Large', 'Larger'];

  AppSettings copyWith({
    String? alarmSoundId,
    String? childAlarmSoundId,
    bool? useChildSounds,
    double? alarmVolume,
    bool? alarmVibrate,
    double? textScale,
    bool? reduceMotion,
  }) =>
      AppSettings(
        alarmSoundId: alarmSoundId ?? this.alarmSoundId,
        childAlarmSoundId: childAlarmSoundId ?? this.childAlarmSoundId,
        useChildSounds: useChildSounds ?? this.useChildSounds,
        alarmVolume: alarmVolume ?? this.alarmVolume,
        alarmVibrate: alarmVibrate ?? this.alarmVibrate,
        textScale: textScale ?? this.textScale,
        reduceMotion: reduceMotion ?? this.reduceMotion,
      );

  Map<String, Object?> toJson() => {
        'v': 1,
        'alarmSound': alarmSoundId,
        'childAlarmSound': childAlarmSoundId,
        'useChildSounds': useChildSounds,
        'alarmVolume': alarmVolume,
        'alarmVibrate': alarmVibrate,
        'textScale': textScale,
        'reduceMotion': reduceMotion,
      };

  /// Reads saved settings; anything missing or no longer valid (e.g. a sound
  /// that was removed) falls back to the default.
  static AppSettings fromJson(Map<String, dynamic> j) {
    const d = AppSettings();
    String sound(Object? v, List<AlarmSound> list, String fallback) =>
        v is String && list.any((s) => s.id == v) ? v : fallback;
    final scale = (j['textScale'] as num?)?.toDouble();
    final volume = (j['alarmVolume'] as num?)?.toDouble();
    return AppSettings(
      alarmSoundId: sound(j['alarmSound'], kAlarmSounds, d.alarmSoundId),
      childAlarmSoundId: sound(j['childAlarmSound'], kChildAlarmSounds, d.childAlarmSoundId),
      useChildSounds: j['useChildSounds'] as bool? ?? d.useChildSounds,
      alarmVolume: volume == null ? d.alarmVolume : volume.clamp(0.0, 1.0),
      alarmVibrate: j['alarmVibrate'] as bool? ?? d.alarmVibrate,
      textScale: scale != null && textScaleOptions.contains(scale) ? scale : d.textScale,
      reduceMotion: j['reduceMotion'] as bool? ?? d.reduceMotion,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is AppSettings &&
      other.alarmSoundId == alarmSoundId &&
      other.childAlarmSoundId == childAlarmSoundId &&
      other.useChildSounds == useChildSounds &&
      other.alarmVolume == alarmVolume &&
      other.alarmVibrate == alarmVibrate &&
      other.textScale == textScale &&
      other.reduceMotion == reduceMotion;

  @override
  int get hashCode =>
      Object.hash(alarmSoundId, childAlarmSoundId, useChildSounds, alarmVolume, alarmVibrate, textScale, reduceMotion);
}

/// Saved per account on the device and reloaded when another account signs in.
final appSettingsProvider = NotifierProvider<AppSettingsNotifier, AppSettings>(AppSettingsNotifier.new);

class AppSettingsNotifier extends Notifier<AppSettings> {
  static const storePrefix = 'app_settings_v1:';

  String _email = '';

  @override
  AppSettings build() {
    _email = ref.watch(userProvider.select((u) => u.email.trim().toLowerCase()));
    return AppSettings.fromJson(readAccountJson(ref, storePrefix, _email));
  }

  void update(AppSettings Function(AppSettings current) change) {
    final next = change(state);
    if (next == state) return;
    state = next;
    writeAccountJson(ref, storePrefix, _email, next.toJson());
  }
}

/// Removes everything Settings saved for [email] (used when the account is deleted).
void forgetAccountSettings(Ref ref, String email) {
  removeAccountJson(ref, AppSettingsNotifier.storePrefix, email);
  removeAccountJson(ref, SettingsNotifier.storePrefix, email);
}

/// Whether the child-friendly collection applies now (Baby & Parent mode active).
final childSoundsAvailableProvider = Provider<bool>((ref) => ref.watch(activeModeIdProvider) == kBabyModeId);

/// The sound the alarm uses right now: the child-friendly choice while Baby &
/// Parent mode is active (and the parent kept it on), otherwise the global one.
final effectiveAlarmSoundProvider = Provider<AlarmSound>((ref) {
  final s = ref.watch(appSettingsProvider);
  if (ref.watch(childSoundsAvailableProvider) && s.useChildSounds) {
    return alarmSoundById(s.childAlarmSoundId, collection: kChildAlarmSounds);
  }
  return alarmSoundById(s.alarmSoundId);
});
