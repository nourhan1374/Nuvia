/// Whole years between [birth] and [today] (defaults to now).
int ageFromBirthDate(DateTime birth, {DateTime? today}) {
  final now = today ?? DateTime.now();
  var years = now.year - birth.year;
  if (now.month < birth.month || (now.month == birth.month && now.day < birth.day)) years--;
  return years;
}

/// Who the account belongs to. Decides which part of the app it can open.
///
/// * [user]   – a sleeper with a mattress (all sleep modes except Doctor).
/// * [doctor] – a clinician: only the doctor dashboard, never their own sleep.
enum UserRole { user, doctor }

/// Picked by the user at sign-up.
enum Gender {
  male('Male'),
  female('Female');

  const Gender(this.label);
  final String label;

  /// Reads a stored value ("male" / "female"); null when missing or unknown.
  static Gender? fromName(String? name) {
    for (final g in Gender.values) {
      if (g.name == name) return g;
    }
    return null;
  }
}

class UserProfile {
  const UserProfile({
    required this.firstName,
    required this.lastName,
    required this.email,
    required this.birthDate,
    required this.nationality,
    required this.phone,
    required this.heightCm,
    required this.weightKg,
    this.gender,
    this.role = UserRole.user,
  });

  /// Signed-out / not-yet-created state.
  static const UserProfile empty = UserProfile(
    firstName: '',
    lastName: '',
    email: '',
    birthDate: null,
    nationality: '',
    phone: '',
    heightCm: 170,
    weightKg: 65,
  );

  final String firstName;
  final String lastName;
  final String email;
  final DateTime? birthDate;

  /// Derived from [birthDate], so it never goes stale. 0 when unknown.
  int get age => birthDate == null ? 0 : ageFromBirthDate(birthDate!);
  final String nationality;
  final String phone;
  final int heightCm;
  final int weightKg;

  /// Null for doctors and for accounts made before gender was asked.
  final Gender? gender;
  final UserRole role;

  bool get isDoctor => role == UserRole.doctor;

  /// Full name, used across the app (home greeting, profile header).
  String get name => '${firstName.trim()} ${lastName.trim()}'.trim();

  String get initials {
    if (isDoctor && name.isEmpty) return 'Dr';
    final f = firstName.trim();
    final l = lastName.trim();
    if (f.isEmpty && l.isEmpty) return '?';
    if (l.isEmpty) return f[0].toUpperCase();
    if (f.isEmpty) return l[0].toUpperCase();
    return (f[0] + l[0]).toUpperCase();
  }

  UserProfile copyWith({
    String? firstName,
    String? lastName,
    String? email,
    DateTime? birthDate,
    String? nationality,
    String? phone,
    int? heightCm,
    int? weightKg,
    Gender? gender,
    UserRole? role,
  }) =>
      UserProfile(
        firstName: firstName ?? this.firstName,
        lastName: lastName ?? this.lastName,
        email: email ?? this.email,
        birthDate: birthDate ?? this.birthDate,
        nationality: nationality ?? this.nationality,
        phone: phone ?? this.phone,
        heightCm: heightCm ?? this.heightCm,
        weightKg: weightKg ?? this.weightKg,
        gender: gender ?? this.gender,
        role: role ?? this.role,
      );
}

class PairedDevice {
  const PairedDevice({
    required this.id,
    required this.name,
    required this.serial,
    required this.firmware,
    required this.signal,
    required this.online,
  });

  final String id;
  final String name;
  final String serial;
  final String firmware;
  final double signal; // 0..1
  final bool online;
}
