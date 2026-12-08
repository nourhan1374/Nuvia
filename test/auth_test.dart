import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nuvia/core/api/providers.dart';
import 'package:nuvia/core/models/user_profile.dart';
import 'package:nuvia/features/user_management/auth_service.dart';
import 'package:nuvia/features/user_management/auth_validators.dart';
import 'package:nuvia/core/navigation/app_router.dart';
import 'package:nuvia/features/user_management/dial_codes.dart';

void main() {
  group('email (any provider)', () {
    test('accepts any valid address', () {
      for (final ok in [
        'nour@gmail.com',
        '  nour.ahmed+1@gmail.com ',
        'nour@yahoo.com',
        'dr.sara@hospital.org',
        'nour@gmail.com.eg',
        'a.b@uni.edu.eg',
      ]) {
        expect(validateEmail(ok), isNull, reason: ok);
      }
    });

    test('rejects malformed addresses', () {
      for (final bad in ['', 'nour', 'nour@gmail', 'nour gmail.com', '@gmail.com', 'nour@.com', 'no..ur@gmail.com', 'nour@gmail.c']) {
        expect(validateEmail(bad), isNotNull, reason: bad);
      }
    });

    test('rejects capital letters', () {
      for (final bad in ['Nour@gmail.com', 'nour@GMAIL.com', 'NOUR@GMAIL.COM', 'nour.Ahmed@yahoo.com']) {
        expect(validateEmail(bad), isNotNull, reason: bad);
      }
    });
  });

  group('typed hours of sleep', () {
    test('reads 8, 7.5, 7,5 and 7:30', () {
      expect(parseSleepHours('8'), 8);
      expect(parseSleepHours('7.5'), 7.5);
      expect(parseSleepHours('7,5'), 7.5);
      expect(parseSleepHours('7:30'), 7.5);
      expect(parseSleepHours('7:75'), isNull);
      expect(parseSleepHours('abc'), isNull);
    });

    test('validates the range', () {
      expect(validateSleepHours('8'), isNull);
      expect(validateSleepHours(''), isNotNull);
      expect(validateSleepHours('2'), isNotNull);
      expect(validateSleepHours('15'), isNotNull);
      expect(formatHours(8), '8');
      expect(formatHours(7.5), '7.5');
      expect(formatHours(10), '10');
    });
  });

  group('new password rules', () {
    test('accepts a strong password', () {
      expect(validateNewPassword('Abcdef1!'), isNull);
    });

    test('rejects each missing rule', () {
      const bad = {
        'Ab1!': 'too short',
        'abcdef1!': 'no uppercase',
        'ABCDEF1!': 'no lowercase',
        'Abcdefg!': 'no number',
        'Abcdefg1': 'no special character',
        'Abcdef 1!': 'contains a space',
        '': 'empty',
      };
      bad.forEach((password, reason) {
        expect(validateNewPassword(password), isNotNull, reason: reason);
      });
    });
  });

  group('profile fields', () {
    test('names', () {
      expect(validateName('Nour'), isNull);
      expect(validateName('نور'), isNull);
      expect(validateName("O'Neil"), isNull);
      for (final bad in ['', 'N', 'Nour1']) {
        expect(validateName(bad), isNotNull, reason: bad);
      }
    });

    test('birth date', () {
      final today = DateTime(2026, 11, 28);
      expect(validateBirthDate(DateTime(2004, 5, 12), today: today), isNull);
      expect(validateBirthDate(null, today: today), isNotNull);
      expect(validateBirthDate(DateTime(2027, 1, 1), today: today), isNotNull); // future
      expect(validateBirthDate(DateTime(2026, 6, 1), today: today), isNotNull); // under 1 year
      expect(validateBirthDate(DateTime(1900, 1, 1), today: today), isNotNull); // over 100
    });

    test('age is derived from the birth date', () {
      final today = DateTime(2026, 11, 28);
      expect(ageFromBirthDate(DateTime(2004, 11, 28), today: today), 22); // birthday today
      expect(ageFromBirthDate(DateTime(2004, 11, 29), today: today), 21); // tomorrow
      expect(formatBirthDate(DateTime(2004, 5, 2)), '2 May 2004');
    });

    test('wifi password', () {
      expect(validateWifiPassword('12345678'), isNull);
      expect(validateWifiPassword(''), isNotNull);
      expect(validateWifiPassword('short'), isNull); // no minimum length any more
    });

    test('phone', () {
      expect(validatePhone('+201012345678'), isNull);
      expect(validatePhone('01012345678'), isNull);
      expect(validatePhone('+20 101-234 5678'), isNull);
      expect(validatePhone('123'), isNotNull);
      expect(validatePhone(''), isNotNull);
      expect(normalizePhone('+20 (101) 234-5678'), '+201012345678');
    });

    test('phone starts with the nationality dial code', () {
      expect(applyDialCode('', null, 'Egyptian'), '+20');
      expect(applyDialCode('+20', 'Egyptian', 'Saudi'), '+966');
      expect(applyDialCode('+2010', 'Egyptian', 'Saudi'), '+96610');
      expect(applyDialCode('0555123456', 'Egyptian', 'Saudi'), '0555123456'); // typed number kept
      expect(applyDialCode('', null, 'Other'), '');
      expect(normalizePhoneFor('+20 010 1234 5678', 'Egyptian'), '+201012345678');
    });

    test('phone field: digits only, country code is a fixed prefix', () {
      // always 10 digits after the country code
      expect(validatePhoneDigits('1012345678', dialCode: '+20'), isNull); // +20 + 10
      expect(validatePhoneDigits('101234567', dialCode: '+20'), isNotNull); // only 9
      expect(validatePhoneDigits('10123456789', dialCode: '+20'), isNotNull); // 11
      expect(validatePhoneDigits('0101234567', dialCode: '+20'), isNotNull); // leading 0
      expect(validatePhoneDigits('5012345678', dialCode: '+966'), isNull); // +966 + 10
      expect(validatePhoneDigits('5551234567', dialCode: '+1876'), isNull); // long code, still 10
      expect(validatePhoneDigits('0555123456'), isNull); // no country code: 10 digits
      expect(validatePhoneDigits(''), isNotNull);
      expect(validatePhoneDigits('+20101234567', dialCode: '+20'), isNotNull); // no + or symbols
      expect(validatePhoneDigits('101-234567', dialCode: '+20'), isNotNull);
      expect(phoneDigitsAfterCode('+20'), 10);
      expect(phoneDigitsAfterCode('+1876'), 10);
      expect(phoneDigitsAfterCode(null), 10);
      expect(dialPrefixFor('Egyptian'), '+20 ');
      expect(dialPrefixFor('Other'), isNull);
      expect(buildPhone('01012345678', 'Egyptian'), '+201012345678');
      expect(buildPhone('1012345678', 'Egyptian'), '+201012345678');
      expect(buildPhone('0555123456', 'Other'), '0555123456');
      expect(localPhone('+201012345678', 'Egyptian'), '1012345678');
    });

    test('gender', () {
      expect(validateGender(null), isNotNull);
      expect(validateGender(Gender.female), isNull);
      expect(Gender.fromName('male'), Gender.male);
      expect(Gender.fromName(null), isNull);
      expect(UserProfile.empty.copyWith(gender: Gender.male).gender, Gender.male);
    });

    test('initials', () {
      expect(UserProfile.empty.initials, '?');
      expect(UserProfile.empty.copyWith(firstName: 'nour', lastName: 'ahmed').initials, 'NA');
    });
  });

  group('static AuthService', () {
    final profile = UserProfile(
      firstName: 'Nour',
      lastName: 'Ahmed',
      email: 'nour@gmail.com',
      birthDate: DateTime(2004, 5, 12),
      nationality: 'Egyptian',
      phone: '+201012345678',
      heightCm: 165,
      weightKg: 58,
    );

    test('register signs in, login works, bad credentials fail', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final auth = container.read(authServiceProvider);

      expect(auth.emailExists('nour@gmail.com'), isFalse);
      expect((await auth.login('nour@gmail.com', 'Abcdef1!')).success, isFalse); // no account yet

      final created = await auth.register(email: 'nour@gmail.com', password: 'Abcdef1!', profile: profile);
      expect(created.success, isTrue);
      expect(container.read(userProvider).firstName, 'Nour');

      auth.logout();
      expect(container.read(userProvider).email, isEmpty);

      expect((await auth.login('NOUR@gmail.com', 'Abcdef1!')).success, isTrue); // email is case-insensitive
      expect(container.read(userProvider).email, 'nour@gmail.com');

      final wrong = await auth.login('nour@gmail.com', 'wrong');
      expect(wrong.success, isFalse);
      expect(wrong.error, 'Incorrect email or password');
    });

    test('duplicate email is rejected, edits survive logout, delete removes the account', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final auth = container.read(authServiceProvider);

      await auth.register(email: 'nour@gmail.com', password: 'Abcdef1!', profile: profile);
      expect((await auth.register(email: 'Nour@gmail.com', password: 'Other123!', profile: profile)).success, isFalse);

      auth.updateProfile(profile.copyWith(firstName: 'Nourhan'));
      auth.logout();
      await auth.login('nour@gmail.com', 'Abcdef1!');
      expect(container.read(userProvider).firstName, 'Nourhan');

      auth.deleteAccount();
      expect(auth.emailExists('nour@gmail.com'), isFalse);
      expect(container.read(userProvider).email, isEmpty);
    });
  });

  group('roles', () {
    test('doctor accounts: email + password only, doctor mode, no switching', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final auth = container.read(authServiceProvider);

      final doctor = UserProfile.empty.copyWith(email: 'dr.sara@hospital.org', role: UserRole.doctor);
      expect((await auth.register(email: 'dr.sara@hospital.org', password: 'Abcdef1!', profile: doctor)).success, isTrue);
      expect(container.read(userProvider).isDoctor, isTrue);
      expect(container.read(activeModeIdProvider), kDoctorModeId);

      expect(auth.setMode('standard'), isFalse); // a doctor stays a doctor
      expect(container.read(activeModeIdProvider), kDoctorModeId);

      auth.updateProfile(container.read(userProvider).copyWith(firstName: 'Sara', role: UserRole.user));
      expect(container.read(userProvider).isDoctor, isTrue); // role can't be edited

      auth.logout();
      await auth.login('dr.sara@hospital.org', 'Abcdef1!');
      expect(container.read(activeModeIdProvider), kDoctorModeId);
    });

    test('users can switch mode after sign-up, never into Doctor; it stays with the account', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final auth = container.read(authServiceProvider);
      await auth.register(email: 'nour@yahoo.com', password: 'Abcdef1!', profile: UserProfile.empty.copyWith(email: 'nour@yahoo.com'));

      expect(auth.setMode(kDoctorModeId), isFalse); // never doctor
      expect(auth.setMode('student', goalHours: 7.5), isTrue); // the sign-up choice
      expect(auth.setMode('athlete', goalHours: 9), isTrue); // switching later is allowed
      expect(container.read(activeModeIdProvider), 'athlete');
      expect(container.read(sleepGoalProvider), 9);

      auth.logout();
      await auth.login('nour@yahoo.com', 'Abcdef1!');
      expect(container.read(activeModeIdProvider), 'athlete'); // saved on the account
      expect(container.read(sleepGoalProvider), 9);
      expect(auth.setMode('student'), isTrue); // and again
      expect(auth.setMode(kDoctorModeId), isFalse);
      expect(container.read(activeModeIdProvider), 'student');
      expect(container.read(userModesProvider).any((m) => m.id == kDoctorModeId), isFalse);
    });

    test('route guard', () {
      final user = UserProfile.empty.copyWith(email: 'nour@yahoo.com');
      final doctor = UserProfile.empty.copyWith(email: 'dr@x.org', role: UserRole.doctor);

      expect(guardRoute(UserProfile.empty, '/home'), '/login');
      expect(guardRoute(UserProfile.empty, '/register'), isNull);

      expect(guardRoute(doctor, '/home'), '/doctor');
      expect(guardRoute(doctor, '/pair'), '/doctor');
      expect(guardRoute(doctor, '/modes/standard'), '/doctor');
      expect(guardRoute(doctor, '/doctor/patient/sara'), isNull);
      expect(guardRoute(doctor, '/profile'), isNull);

      expect(guardRoute(user, '/doctor'), '/home');
      expect(guardRoute(user, '/modes/doctor'), '/modes');
      expect(guardRoute(user, '/hub/doctor'), '/home');
      expect(guardRoute(user, '/modes/student'), isNull);
      expect(guardRoute(user, '/modes/change'), isNull);
      expect(guardRoute(doctor, '/modes/change'), '/doctor');
    });
  });

  group('per-account data', () {
    test('devices and mode stay with their own account', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final auth = container.read(authServiceProvider);

      await auth.register(email: 'a@x.com', password: 'Abcdef1!', profile: UserProfile.empty.copyWith(email: 'a@x.com'));
      container.read(devicesProvider.notifier).state = const [
        PairedDevice(id: 'd1', name: 'NUVIA Mattress', serial: 'NV-1', firmware: 'v1', signal: 1, online: true),
      ];
      auth.logout();
      expect(container.read(devicesProvider), isEmpty);

      await auth.register(email: 'b@x.com', password: 'Abcdef1!', profile: UserProfile.empty.copyWith(email: 'b@x.com'));
      expect(container.read(devicesProvider), isEmpty);
      auth.logout();

      await auth.login('a@x.com', 'Abcdef1!');
      expect(container.read(devicesProvider).single.serial, 'NV-1');
    });
  });
}
