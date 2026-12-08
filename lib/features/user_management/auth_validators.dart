/// Client-side validation for the auth and profile forms.
///
/// These rules give instant feedback only. The backend MUST validate the same
/// rules again (never trust the client), and is the only place that may hash
/// and store passwords.
library;

import 'package:flutter/services.dart';

import '../../core/models/user_profile.dart';

const int kMinAge = 1;
const int kMaxAge = 100;

/// name@domain.tld — any provider (Gmail, Outlook, Yahoo, a work domain, …).
/// Lowercase only: capital letters are rejected.
final RegExp _emailRe = RegExp(
  r'^[a-z0-9._%+-]+@[a-z0-9-]+(\.[a-z0-9-]+)*\.[a-z]{2,}$',
);
final RegExp _nameRe = RegExp(r"^\p{L}[\p{L}\s'-]*$", unicode: true);
final RegExp _phoneRe = RegExp(r'^\+?[0-9]{10,15}$');

/// Email fields never hold capital letters: anything typed or pasted in
/// uppercase is turned into lowercase as you type.
class LowercaseEmailFormatter extends TextInputFormatter {
  const LowercaseEmailFormatter();

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) =>
      newValue.copyWith(text: newValue.text.toLowerCase());
}

/// Any valid email address is accepted, not only Gmail — in lowercase only.
String? validateEmail(String? v) {
  final value = v?.trim() ?? '';
  if (value.isEmpty) return 'Please enter your email';
  if (RegExp(r'[A-Z]').hasMatch(value)) return 'Use lowercase letters only (no capital letters)';
  if (value.contains('..') || value.startsWith('.') || value.contains('.@') || !_emailRe.hasMatch(value)) {
    return 'Enter a valid email, e.g. name@example.com';
  }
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

/// Digits the user types after the country code: always 10
/// ("+20" + 1012345678, "+966" + 5012345678).
const int kPhoneDigits = 10;

/// How many digits go after [dialCode]. The same for every country:
/// [kPhoneDigits], whatever the length of the code.
int phoneDigitsAfterCode(String? dialCode) => kPhoneDigits;

/// The phone field takes digits only (the country code is a fixed prefix).
/// Exactly [kPhoneDigits] digits must follow the country code, and the
/// local leading 0 is left out ("+20 1012345678", not "+20 01012345678").
String? validatePhoneDigits(String? v, {String? dialCode}) {
  final d = (v ?? '').trim();
  if (d.isEmpty) return 'Please enter your phone number';
  if (!RegExp(r'^[0-9]+$').hasMatch(d)) return 'Use numbers only';
  if (dialCode != null && d.startsWith('0')) {
    return 'Leave out the first 0: enter the $kPhoneDigits numbers after $dialCode';
  }
  if (d.length != kPhoneDigits) {
    return dialCode == null
        ? 'Phone number must be $kPhoneDigits numbers'
        : 'Enter $kPhoneDigits numbers after $dialCode';
  }
  return null;
}

/// Gender has to be picked at sign-up.
String? validateGender(Gender? g) => g == null ? 'Please choose your gender' : null;

String? validateRequired(String? v, String message) => (v ?? '').trim().isEmpty ? message : null;

/// Wi-Fi password sent to the ESP32. No minimum length: anything typed is
/// accepted (the field caps it at 63 characters).
String? validateWifiPassword(String? v) {
  final p = v ?? '';
  if (p.isEmpty) return 'Please enter your Wi-Fi password';
  return null;
}

const double kMinSleepHours = 3;
const double kMaxSleepHours = 14;

/// Reads hours of sleep typed by the user: "8", "7.5", "7,5" or "7:30".
/// Returns null when it can't be read.
double? parseSleepHours(String? v) {
  final s = (v ?? '').trim().replaceAll(',', '.');
  if (s.isEmpty) return null;
  final hm = RegExp(r'^(\d{1,2}):(\d{1,2})$').firstMatch(s);
  if (hm != null) {
    final h = int.parse(hm.group(1)!);
    final m = int.parse(hm.group(2)!);
    if (m > 59) return null;
    return h + m / 60;
  }
  if (!RegExp(r'^\d{1,2}(\.\d{1,2})?$').hasMatch(s)) return null;
  return double.parse(s);
}

String? validateSleepHours(String? v) {
  if ((v ?? '').trim().isEmpty) return 'Please enter your hours of sleep';
  final h = parseSleepHours(v);
  if (h == null) return 'Write it like 8, 7.5 or 7:30';
  if (h < kMinSleepHours || h > kMaxSleepHours) {
    return 'Choose between ${kMinSleepHours.round()} and ${kMaxSleepHours.round()} hours';
  }
  return null;
}

/// 8 → "8", 7.5 → "7.5", 7.25 → "7.25".
String formatHours(double h) {
  var s = h.toStringAsFixed(2);
  s = s.replaceFirst(RegExp(r'0+$'), '');
  return s.endsWith('.') ? s.substring(0, s.length - 1) : s;
}
