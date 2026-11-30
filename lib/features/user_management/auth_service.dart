import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/providers.dart';
import '../../core/models/user_profile.dart';

class AuthResult {
  const AuthResult.ok() : error = null;
  const AuthResult.fail(this.error);

  final String? error;
  bool get success => error == null;
}

class _Account {
  const _Account(this.password, this.profile);
  final String password;
  final UserProfile profile;
}

/// STATIC (front-end only) authentication.
///
/// Accounts are kept in memory, so they are lost when the app restarts.
/// Passwords are stored in plain text here ONLY because this is mock data.
/// When the Spring Boot API is ready, replace the bodies of [register],
/// [login], [updateProfile] and [deleteAccount] with `ApiClient` calls: the
/// server hashes passwords (BCrypt) and returns a token, and the app keeps that
/// token in secure storage. The screens do not need to change.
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
    _accounts[k] = _Account(password, profile);
    _ref.read(userProvider.notifier).state = profile; // signed in
    return const AuthResult.ok();
  }

  Future<AuthResult> login(String email, String password) async {
    await Future<void>.delayed(const Duration(milliseconds: 900)); // simulated network
    final account = _accounts[_key(email)];
    // Same message for "no such email" and "wrong password" on purpose.
    if (account == null || account.password != password) {
      return const AuthResult.fail('Incorrect email or password');
    }
    _ref.read(userProvider.notifier).state = account.profile;
    return const AuthResult.ok();
  }

  /// Saves edits made on the profile screen.
  void updateProfile(UserProfile profile) {
    final k = _key(profile.email);
    final account = _accounts[k];
    if (account != null) _accounts[k] = _Account(account.password, profile);
    _ref.read(userProvider.notifier).state = profile;
  }

  void logout() {
    _ref.read(userProvider.notifier).state = UserProfile.empty;
  }

  void deleteAccount() {
    _accounts.remove(_key(_ref.read(userProvider).email));
    logout();
  }
}

final authServiceProvider = Provider<AuthService>((ref) => AuthService(ref));
