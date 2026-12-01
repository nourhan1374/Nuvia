import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/providers.dart';
import '../../core/models/user_profile.dart';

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
  String modeId = 'standard';
  double goalHours = 8;

  /// Set when the user picks their mode during sign-up. From then on the mode
  /// can't be switched (its goal and schedule can still be edited).
  bool modeChosen = false;
}

/// STATIC (front-end only) authentication.
///
/// Accounts are kept in memory, so they are lost when the app restarts.
/// Passwords are stored in plain text here ONLY because this is mock data.
/// When the Spring Boot API is ready, replace the bodies of [register],
/// [login], [updateProfile] and [deleteAccount] with `ApiClient` calls: the
/// server hashes passwords (BCrypt), returns a token AND the account's role,
/// and must enforce the same role rules (a user can never open doctor data).
class AuthService {
  AuthService(this._ref);

  final Ref _ref;
  final Map<String, _Account> _accounts = {};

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
    if (account != null) account.profile = safe;
    _ref.read(userProvider.notifier).state = safe;
  }

  /// Sets the sleep mode. Users choose it ONCE, during sign-up; after that only
  /// the same mode is accepted (e.g. saving a new goal). Doctors stay in Doctor
  /// mode and users can never switch into it.
  bool setMode(String modeId, {double? goalHours}) {
    final user = _ref.read(userProvider);
    if (!canUseMode(user, modeId)) return false;
    final account = _accounts[_key(user.email)];
    if (account != null && !user.isDoctor) {
      if (account.modeChosen && modeId != _ref.read(activeModeIdProvider)) return false;
      account
        ..modeChosen = true
        ..modeId = modeId;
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
    }
    _reset();
  }

  void deleteAccount() {
    _accounts.remove(_key(_ref.read(userProvider).email));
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
    _ref.read(activeModeIdProvider.notifier).state = 'standard';
    _ref.read(sleepGoalProvider.notifier).state = 8;
  }
}

/// Role rule shared by the router, the screens and [AuthService.setMode].
bool canUseMode(UserProfile user, String modeId) =>
    user.isDoctor ? modeId == kDoctorModeId : modeId != kDoctorModeId;

final authServiceProvider = Provider<AuthService>((ref) => AuthService(ref));
