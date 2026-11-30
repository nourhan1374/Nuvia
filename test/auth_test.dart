import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nuvia/core/api/providers.dart';
import 'package:nuvia/core/models/user_profile.dart';
import 'package:nuvia/features/user_management/auth_service.dart';
import 'package:nuvia/features/user_management/auth_validators.dart';
import 'package:nuvia/features/user_management/dial_codes.dart';

void main() {
  group('email (Gmail only)', () {
    test('accepts gmail addresses', () {
      expect(validateEmail('nour@gmail.com'), isNull);
      expect(validateEmail('  Nour.Ahmed+1@GMAIL.com '), isNull);
    });

    test('rejects everything else', () {
      for (final bad in ['', 'nour@yahoo.com', 'nour@gmail.co', 'nour@gmail.com.eg', 'nour gmail.com', '@gmail.com']) {
        expect(validateEmail(bad), isNotNull, reason: bad);
      }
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
      expect(validateWifiPassword('short'), isNotNull);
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
}
