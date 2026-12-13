import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'providers.dart';

/// Small JSON documents saved on the device per account (email), the same way
/// `AuthService` and `PersonalizationSync` keep their data. Used by the app
/// settings so each person on a shared phone keeps their own choices.
///
/// When the backend exists, swap [readAccountJson]/[writeAccountJson] for
/// `ApiClient` calls; the notifiers using them stay the same.

/// Fallback where no device storage was set up (unit tests): data lives in
/// memory for as long as the ProviderContainer does.
final accountMemoryStoreProvider = Provider<Map<String, String>>((ref) => {});

SharedPreferences? _prefs(Ref ref) {
  try {
    return ref.read(prefsProvider);
  } catch (_) {
    return null;
  }
}

String? accountStoreKey(String prefix, String email) {
  final e = email.trim().toLowerCase();
  return e.isEmpty ? null : '$prefix$e';
}

/// The saved document for [email], or an empty map (signed out, nothing saved
/// yet, or unreadable data from an older version).
Map<String, dynamic> readAccountJson(Ref ref, String prefix, String email) {
  final key = accountStoreKey(prefix, email);
  if (key == null) return const {};
  final raw = _prefs(ref)?.getString(key) ?? ref.read(accountMemoryStoreProvider)[key];
  if (raw == null) return const {};
  try {
    return (jsonDecode(raw) as Map).cast<String, dynamic>();
  } catch (_) {
    return const {};
  }
}

/// Saves [data] for [email]. Ignored while signed out.
void writeAccountJson(Ref ref, String prefix, String email, Map<String, Object?> data) {
  final key = accountStoreKey(prefix, email);
  if (key == null) return;
  final raw = jsonEncode(data);
  final prefs = _prefs(ref);
  if (prefs != null) {
    prefs.setString(key, raw);
  } else {
    ref.read(accountMemoryStoreProvider)[key] = raw;
  }
}

/// Removes [email]'s document (account deleted).
void removeAccountJson(Ref ref, String prefix, String email) {
  final key = accountStoreKey(prefix, email);
  if (key == null) return;
  _prefs(ref)?.remove(key);
  ref.read(accountMemoryStoreProvider).remove(key);
}
