/// Client-side validation for the auth and profile forms.
///
/// These rules give instant feedback only. The backend MUST validate the same
/// rules again (never trust the client), and is the only place that may hash
/// and store passwords.
library;

import '../../core/models/user_profile.dart';

const int kMinAge = 1;
const int kMaxAge = 100;

final RegExp _gmailRe = RegExp(r'^[A-Za-z0-9._%+-]+@gmail\.com$', caseSensitive: false);
final RegExp _nameRe = RegExp(r"^\p{L}[\p{L}\s'-]*$", unicode: true);
final RegExp _phoneRe = RegExp(r'^\+?[0-9]{8,15}$');

/// Only Gmail addresses are accepted (name@gmail.com).
String? validateEmail(String? v) {
  final value = v?.trim() ?? '';
  if (value.isEmpty) return 'Please enter your email';
  if (!_gmailRe.hasMatch(value)) return 'Use a Gmail address, e.g. name@gmail.com';
  return null;
}

/// One password rule, shown live as a checklist while the user types.
class PasswordRule {
  const PasswordRule(this.label, this.test);
  final String label;
  final bool Function(String) test;
}

final List<PasswordRule> kPasswordRules = [
  PasswordRule('At least 8 characters', (p) => p.length >= 8),
  PasswordRule('One uppercase letter (A-Z)', (p) => RegExp(r'[A-Z]').hasMatch(p)),
  PasswordRule('One lowercase letter (a-z)', (p) => RegExp(r'[a-z]').hasMatch(p)),
  PasswordRule('One number (0-9)', (p) => RegExp(r'[0-9]').hasMatch(p)),
  PasswordRule('One special character (! @ # % & ...)', (p) => RegExp(r'[^A-Za-z0-9\s]').hasMatch(p)),
  PasswordRule('No spaces', (p) => p.isNotEmpty && !RegExp(r'\s').hasMatch(p)),
];

bool passwordMeetsAllRules(String p) => kPasswordRules.every((r) => r.test(p));

/// Used when CREATING a password.
String? validateNewPassword(String? v) {
  final p = v ?? '';
  if (p.isEmpty) return 'Please create a password';
  if (!passwordMeetsAllRules(p)) return 'Password does not meet all the rules below';
  return null;
}

/// Used on the login screen: only checks that something was typed
/// (the real check is the server's job).
String? validateLoginPassword(String? v) {
  if (v == null || v.isEmpty) return 'Please enter your password';
  return null;
}

String? validateName(String? v, {String label = 'name'}) {
  final s = (v ?? '').trim();
  if (s.isEmpty) return 'Please enter your $label';
  if (s.length < 2) return 'Your $label is too short';
  if (!_nameRe.hasMatch(s)) return 'Use letters only';
  return null;
}

String? validateBirthDate(DateTime? d, {DateTime? today}) {
  if (d == null) return 'Please select your birth date';
  final now = today ?? DateTime.now();
  if (d.isAfter(now)) return 'Birth date can\'t be in the future';
  final age = ageFromBirthDate(d, today: now);
  if (age < kMinAge || age > kMaxAge) return 'Please select a valid birth date';
  return null;
}

/// "12 May 2004".
String formatBirthDate(DateTime d) {
  const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  return '${d.day} ${months[d.month - 1]} ${d.year}';
}

/// Removes spaces, dashes and brackets: "+20 101-234 (5678)" -> "+2010123455678".
String normalizePhone(String v) => v.replaceAll(RegExp(r'[\s\-()]'), '');

String? validatePhone(String? v) {
  final raw = normalizePhone(v ?? '');
  if (raw.isEmpty) return 'Please enter your phone number';
  if (!_phoneRe.hasMatch(raw)) return 'Enter a valid number, e.g. +201012345678';
  return null;
}

String? validateRequired(String? v, String message) => (v ?? '').trim().isEmpty ? message : null;

/// Wi-Fi password sent to the ESP32 (WPA/WPA2 passphrases are 8-63 characters).
String? validateWifiPassword(String? v) {
  final p = v ?? '';
  if (p.isEmpty) return 'Please enter your Wi-Fi password';
  if (p.length < 8) return 'Wi-Fi passwords are at least 8 characters';
  return null;
}
