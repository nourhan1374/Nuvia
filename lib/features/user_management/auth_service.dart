import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/api/providers.dart';
import '../../core/models/user_profile.dart';
import '../personalization/reminders/reminder_sync.dart';
import '../personalization/state/personalization_sync.dart';
import '../settings/state/app_settings.dart';

class AuthResult {
  const AuthResult.ok() : error = null;
  const AuthResult.fail(this.error);

  final String? error;
  bool get success => error == null;
}

/// One stored account plus the state that belongs to it, so two people
/// signing in on the same phone never see each other's mattresses or mode.
class _Account {
  _Account(this.password, this.profile);

  final String password;
  UserProfile profile;
  List<PairedDevice> devices = const [];
  String modeId = kDefaultModeId;
  double goalHours = 8;

  Map<String, Object?> toJson() => {
        'password': password,
        'profile': {
          'firstName': profile.firstName,
          'lastName': profile.lastName,
          'email': profile.email,
          'birthDate': profile.birthDate?.toIso8601String(),
          'nationality': profile.nationality,
          'phone': profile.phone,
          'heightCm': profile.heightCm,
          'weightKg': profile.weightKg,
          'gender': profile.gender?.name,
          'role': profile.role.name,
        },
        'devices': [
          for (final d in devices)
            {'id': d.id, 'name': d.name, 'serial': d.serial, 'firmware': d.firmware, 'signal': d.signal, 'online': d.online},
        ],
        'modeId': modeId,
        'goalHours': goalHours,
      };

  static _Account fromJson(Map<String, dynamic> j) {
    final p = j['profile'] as Map<String, dynamic>;
    final birth = p['birthDate'] as String?;
    final account = _Account(
      j['password'] as String,
      UserProfile(
        firstName: p['firstName'] as String? ?? '',
        lastName: p['lastName'] as String? ?? '',
        email: p['email'] as String? ?? '',
        birthDate: birth == null ? null : DateTime.tryParse(birth),
        nationality: p['nationality'] as String? ?? '',
        phone: p['phone'] as String? ?? '',
        heightCm: (p['heightCm'] as num?)?.toInt() ?? 170,
        weightKg: (p['weightKg'] as num?)?.toInt() ?? 65,
        gender: Gender.fromName(p['gender'] as String?),
        role: p['role'] == UserRole.doctor.name ? UserRole.doctor : UserRole.user,
      ),
    );
    account
      ..devices = [
        for (final d in (j['devices'] as List? ?? const []).cast<Map<String, dynamic>>())
          PairedDevice(
            id: d['id'] as String,
            name: d['name'] as String,
            serial: d['serial'] as String,
            firmware: d['firmware'] as String,
            signal: (d['signal'] as num).toDouble(),
            online: d['online'] as bool,
          ),
      ]
      ..modeId = knownModeId(j['modeId'] as String?) // a removed mode (Standard) falls back
      ..goalHours = (j['goalHours'] as num?)?.toDouble() ?? 8;
    return account;
  }
}

/// STATIC (front-end only) authentication.
///
/// Accounts are saved on the device (browser storage on web), so you can
/// still log in after a refresh or restart. Passwords are stored in plain
/// text here ONLY because this is mock data that never leaves the device.
/// When the Spring Boot API is ready, replace the bodies of [register],
/// [login], [updateProfile] and [deleteAccount] with `ApiClient` calls: the
/// server hashes passwords (BCrypt), returns a token AND the account's role,
/// and must enforce the same role rules (a user can never open doctor data).
class AuthService {
  AuthService(this._ref) {
    _load();
  }

  final Ref _ref;
  final Map<String, _Account> _accounts = {};

  static const _storeKey = 'mock_accounts_v1';

  /// The device storage, or null where none was set up (unit tests): then
  /// accounts simply live in memory.
  SharedPreferences? get _prefs {
    try {
      return _ref.read(prefsProvider);
    } catch (_) {
      return null;
    }
  }

  void _load() {
    final raw = _prefs?.getString(_storeKey);
    if (raw == null) return;
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      map.forEach((k, v) => _accounts[k] = _Account.fromJson(v as Map<String, dynamic>));
    } catch (_) {
      // Unreadable data from an older version: start fresh.
      _accounts.clear();
    }
  }

  void _save() {
    _prefs?.setString(_storeKey, jsonEncode({for (final e in _accounts.entries) e.key: e.value.toJson()}));
  }

  /// Keeps a newly paired (or removed) mattress with the signed-in account.
  void _devicesChanged(List<PairedDevice> devices) {
    final account = _accounts[_key(_ref.read(userProvider).email)];
    if (account == null || identical(account.devices, devices)) return;
    account.devices = devices;
    _save();
  }

  static String _key(String email) => email.trim().toLowerCase();

  bool emailExists(String email) => _accounts.containsKey(_key(email));

  Future<AuthResult> register({
    required String email,
    required String password,
    required UserProfile profile,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 900)); // simulated network
    final k = _key(email);
    if (_accounts.containsKey(k)) {
      return const AuthResult.fail('An account with this email already exists');
    }
    final account = _Account(password, profile.copyWith(email: email.trim()));
    if (profile.isDoctor) account.modeId = kDoctorModeId;
    _accounts[k] = account;
    _save();
    _signIn(account);
    return const AuthResult.ok();
  }

  Future<AuthResult> login(String email, String password) async {
    await Future<void>.delayed(const Duration(milliseconds: 900)); // simulated network
    final account = _accounts[_key(email)];
    // Same message for "no such email" and "wrong password" on purpose.
    if (account == null || account.password != password) {
      return const AuthResult.fail('Incorrect email or password');
    }
    _signIn(account);
    return const AuthResult.ok();
  }

  /// Saves edits made on the profile screen. The role can never be changed here.
  void updateProfile(UserProfile profile) {
    final k = _key(profile.email);
    final account = _accounts[k];
    final safe = account == null ? profile : profile.copyWith(role: account.profile.role);
    if (account != null) {
      account.profile = safe;
      _save();
    }
    _ref.read(userProvider.notifier).state = safe;
  }

  /// Sets the sleep mode and saves it to the signed-in account. Users pick it
  /// at sign-up and can switch to any other user mode later (Profile, Modes
  /// tab, a mode's space). Doctors stay in Doctor mode and users can never
  /// switch into it. Only the mode and its goal change: profile, devices and
  /// sleep history are untouched.
  bool setMode(String modeId, {double? goalHours}) {
    final user = _ref.read(userProvider);
    if (!canUseMode(user, modeId)) return false;
    final account = _accounts[_key(user.email)];
    if (account != null && !user.isDoctor) {
      account.modeId = modeId;
      if (goalHours != null) account.goalHours = goalHours;
      _save();
    }
    _ref.read(activeModeIdProvider.notifier).state = modeId;
    if (goalHours != null) _ref.read(sleepGoalProvider.notifier).state = goalHours;
    return true;
  }

  void logout() {
    final account = _accounts[_key(_ref.read(userProvider).email)];
    if (account != null) {
      account
        ..devices = _ref.read(devicesProvider)
        ..modeId = _ref.read(activeModeIdProvider)
        ..goalHours = _ref.read(sleepGoalProvider);
      _save();
    }
    _reset();
  }

  void deleteAccount() {
    final email = _ref.read(userProvider).email;
    _ref.read(personalizationSyncProvider).forget(email);
    forgetAccountSettings(_ref, email); // Settings: notifications, alarm sound, preferences
    _accounts.remove(_key(email));
    _save();
    _reset();
  }

  void _signIn(_Account a) {
    _ref.read(userProvider.notifier).state = a.profile;
    _ref.read(devicesProvider.notifier).state = a.devices;
    _ref.read(activeModeIdProvider.notifier).state = a.profile.isDoctor ? kDoctorModeId : a.modeId;
    _ref.read(sleepGoalProvider.notifier).state = a.goalHours;
  }

  void _reset() {
    _ref.read(userProvider.notifier).state = UserProfile.empty;
    _ref.read(devicesProvider.notifier).state = const [];
    _ref.read(activeModeIdProvider.notifier).state = kDefaultModeId;
    _ref.read(sleepGoalProvider.notifier).state = 8;
  }
}

/// Role rule shared by the router, the screens and [AuthService.setMode].
bool canUseMode(UserProfile user, String modeId) =>
    user.isDoctor ? modeId == kDoctorModeId : modeId != kDoctorModeId;

final authServiceProvider = Provider<AuthService>((ref) {
  // Loads / saves each account's personalization settings on sign-in and
  // clears them on sign-out (see personalization_sync.dart).
  ref.read(personalizationSyncProvider);
  // Keeps the phone's local reminders in step with the signed-in user's settings.
  ref.read(reminderSyncProvider);
  final auth = AuthService(ref);
  ref.listen<List<PairedDevice>>(devicesProvider, (_, next) => auth._devicesChanged(next));
  return auth;
});
