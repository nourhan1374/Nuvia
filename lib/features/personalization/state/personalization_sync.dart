import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/api/providers.dart';
import '../../../core/models/user_profile.dart';
import 'mode_programs.dart';
import 'personalization_models.dart';
import 'personalization_providers.dart';

/// Keeps every Personalization setting with the account it belongs to.
///
/// Saved per account (email) on the device, the same way `AuthService` keeps
/// accounts: per-mode goals and settings, the schedule, the nightly routine,
/// alarm and bedtime reminder, linked people and each mode's program (exams,
/// training, shifts, trip, partner, bed-exit limits, child setup).
///
/// * Sign-in: that account's settings are loaded (defaults for a new account).
/// * Any change: saved straight away for the signed-in account.
/// * Sign-out: everything returns to defaults, so the next person on this
///   phone never sees the previous person's data.
///
/// The active mode and its goal stay in `AuthService` (they were already
/// stored per account). When the backend exists, replace [_read]/[_write]
/// with `ApiClient` calls; nothing else has to change.
class PersonalizationSync {
  PersonalizationSync(this._ref);

  final Ref _ref;

  /// Used where no device storage exists (unit tests): settings still stay
  /// separate per account for as long as the app runs.
  final Map<String, String> _memory = {};

  String? _key;
  bool _applying = false;

  static const _prefix = 'personalization_v1:';
  static const defaultSchedule = SleepSchedule(TimeOfDay(hour: 23, minute: 0), TimeOfDay(hour: 7, minute: 0));

  SharedPreferences? get _prefs {
    try {
      return _ref.read(prefsProvider);
    } catch (_) {
      return null;
    }
  }

  static String? keyFor(String email) {
    final e = email.trim().toLowerCase();
    return e.isEmpty ? null : '$_prefix$e';
  }

  /// The account whose settings are loaded now (null when signed out).
  String? get currentKey => _key;

  String? _read(String key) => _prefs?.getString(key) ?? _memory[key];

  void _write(String key, String value) {
    final prefs = _prefs;
    if (prefs != null) {
      prefs.setString(key, value);
    } else {
      _memory[key] = value;
    }
  }

  /// Called when the signed-in user changes.
  void switchTo(String email) {
    final key = keyFor(email);
    if (key == _key) return;
    _applying = true;
    try {
      _key = key;
      final raw = key == null ? null : _read(key);
      Map<String, dynamic>? data;
      if (raw != null) {
        try {
          data = jsonDecode(raw) as Map<String, dynamic>;
        } catch (_) {
          data = null; // unreadable (older format): start from defaults
        }
      }
      _apply(data ?? const {});
    } finally {
      _applying = false;
    }
  }

  /// Saves the signed-in account's settings. Ignored while loading or signed out.
  void save() {
    final key = _key;
    if (_applying || key == null) return;
    _write(key, jsonEncode(snapshot()));
  }

  /// Removes a deleted account's settings.
  void forget(String email) {
    final key = keyFor(email);
    if (key == null) return;
    _prefs?.remove(key);
    _memory.remove(key);
  }

  /// Everything that is saved, as JSON-ready data.
  Map<String, Object?> snapshot() {
    final schedule = _ref.read(scheduleProvider);
    return {
      'v': 1,
      'prefs': {for (final e in _ref.read(modePreferencesProvider).entries) e.key: e.value.toJson()},
      'routine': _ref.read(sleepRoutineProvider).toJson(),
      'schedule': {
        'bed': schedule.bedtime.hour * 60 + schedule.bedtime.minute,
        'wake': schedule.wake.hour * 60 + schedule.wake.minute,
      },
      'alarm': _ref.read(alarmOnProvider),
      'reminder': _ref.read(bedtimeReminderOnProvider),
      'contacts': {
        for (final e in _ref.read(careContactsProvider).entries) e.key: [for (final c in e.value) c.toJson()],
      },
      'programs': _ref.read(modeProgramsProvider).toJson(),
    };
  }

  void _apply(Map<String, dynamic> d) {
    Map<String, dynamic> obj(Object? v) => (v as Map?)?.cast<String, dynamic>() ?? const {};
    TimeOfDay time(Object? v, TimeOfDay fallback) =>
        v is num ? TimeOfDay(hour: (v.toInt() ~/ 60) % 24, minute: v.toInt() % 60) : fallback;

    final modes = _ref.read(modesProvider);
    final prefs = <String, ModePreferences>{};
    obj(d['prefs']).forEach((id, v) {
      for (final m in modes) {
        if (m.id == id && v is Map) prefs[id] = ModePreferences.fromJson(v.cast<String, dynamic>(), m);
      }
    });

    final contacts = <String, List<CareContact>>{};
    obj(d['contacts']).forEach((modeId, list) {
      contacts[modeId] = [
        for (final c in (list as List? ?? const []))
          if (c is Map)
            if (CareContact.fromJson(c.cast<String, dynamic>()) case final contact?)
              // Older saves may hold "full view" for a caregiver: limit it (CR03).
              contact.copyWith(access: CareAccess.clampFor(modeId, contact.access)),
      ];
    });

    final s = obj(d['schedule']);
    _ref.read(modePreferencesProvider.notifier).replaceAll(prefs);
    _ref.read(sleepRoutineProvider.notifier).replace(SleepRoutine.fromJson(obj(d['routine'])));
    _ref.read(scheduleProvider.notifier).state = SleepSchedule(
      time(s['bed'], defaultSchedule.bedtime),
      time(s['wake'], defaultSchedule.wake),
    );
    _ref.read(alarmOnProvider.notifier).state = d['alarm'] as bool? ?? true;
    _ref.read(bedtimeReminderOnProvider.notifier).state = d['reminder'] as bool? ?? true;
    _ref.read(careContactsProvider.notifier).replaceAll(contacts);
    _ref.read(modeProgramsProvider.notifier).replace(ModePrograms.fromJson(obj(d['programs'])));
    _ref.read(dismissedSuggestionProvider.notifier).state = null;
  }
}

/// Created together with `authServiceProvider`, so it already listens when
/// the first sign-in happens.
final personalizationSyncProvider = Provider<PersonalizationSync>((ref) {
  final sync = PersonalizationSync(ref);

  ref.listen<UserProfile>(userProvider, (previous, next) {
    if (previous?.email.trim().toLowerCase() != next.email.trim().toLowerCase()) sync.switchTo(next.email);
  });

  void save(Object? _, Object? __) => sync.save();
  ref.listen(modePreferencesProvider, save);
  ref.listen(sleepRoutineProvider, save);
  ref.listen(scheduleProvider, save);
  ref.listen(alarmOnProvider, save);
  ref.listen(bedtimeReminderOnProvider, save);
  ref.listen(careContactsProvider, save);
  ref.listen(modeProgramsProvider, save);

  // Someone may already be signed in when this is first read.
  final email = ref.read(userProvider).email;
  if (PersonalizationSync.keyFor(email) != null) Future.microtask(() => sync.switchTo(email));
  return sync;
});
