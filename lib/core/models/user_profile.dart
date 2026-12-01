/// Whole years between [birth] and [today] (defaults to now).
int ageFromBirthDate(DateTime birth, {DateTime? today}) {
  final now = today ?? DateTime.now();
  var years = now.year - birth.year;
  if (now.month < birth.month || (now.month == birth.month && now.day < birth.day)) years--;
  return years;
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

  /// Full name, used across the app (home greeting, profile header).
  String get name => '${firstName.trim()} ${lastName.trim()}'.trim();

  String get initials {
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
