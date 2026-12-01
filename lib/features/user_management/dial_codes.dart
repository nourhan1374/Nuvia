import 'package:material_ui/material_ui.dart';

/// International dial code for each entry of `kNationalities` ("Other" has none).
const Map<String, String> kDialCodes = {
  'Afghan': '+93',
  'Albanian': '+355',
  'Algerian': '+213',
  'American': '+1',
  'Argentine': '+54',
  'Armenian': '+374',
  'Australian': '+61',
  'Austrian': '+43',
  'Azerbaijani': '+994',
  'Bahraini': '+973',
  'Bangladeshi': '+880',
  'Belgian': '+32',
  'Bolivian': '+591',
  'Bosnian': '+387',
  'Brazilian': '+55',
  'British': '+44',
  'Bulgarian': '+359',
  'Cameroonian': '+237',
  'Canadian': '+1',
  'Chilean': '+56',
  'Chinese': '+86',
  'Colombian': '+57',
  'Croatian': '+385',
  'Cuban': '+53',
  'Cypriot': '+357',
  'Czech': '+420',
  'Danish': '+45',
  'Dutch': '+31',
  'Ecuadorian': '+593',
  'Egyptian': '+20',
  'Emirati': '+971',
  'Eritrean': '+291',
  'Estonian': '+372',
  'Ethiopian': '+251',
  'Filipino': '+63',
  'Finnish': '+358',
  'French': '+33',
  'Georgian': '+995',
  'German': '+49',
  'Ghanaian': '+233',
  'Greek': '+30',
  'Hungarian': '+36',
  'Icelandic': '+354',
  'Indian': '+91',
  'Indonesian': '+62',
  'Iranian': '+98',
  'Iraqi': '+964',
  'Irish': '+353',
  'Israeli': '+972',
  'Italian': '+39',
  'Ivorian': '+225',
  'Jamaican': '+1876',
  'Japanese': '+81',
  'Jordanian': '+962',
  'Kazakh': '+7',
  'Kenyan': '+254',
  'Kuwaiti': '+965',
  'Latvian': '+371',
  'Lebanese': '+961',
  'Libyan': '+218',
  'Lithuanian': '+370',
  'Malaysian': '+60',
  'Mauritanian': '+222',
  'Mexican': '+52',
  'Moroccan': '+212',
  'Nepali': '+977',
  'New Zealander': '+64',
  'Nigerian': '+234',
  'Norwegian': '+47',
  'Omani': '+968',
  'Pakistani': '+92',
  'Palestinian': '+970',
  'Peruvian': '+51',
  'Polish': '+48',
  'Portuguese': '+351',
  'Qatari': '+974',
  'Romanian': '+40',
  'Russian': '+7',
  'Saudi': '+966',
  'Senegalese': '+221',
  'Serbian': '+381',
  'Singaporean': '+65',
  'Slovak': '+421',
  'Slovenian': '+386',
  'Somali': '+252',
  'South African': '+27',
  'South Korean': '+82',
  'Spanish': '+34',
  'Sri Lankan': '+94',
  'Sudanese': '+249',
  'Swedish': '+46',
  'Swiss': '+41',
  'Syrian': '+963',
  'Tanzanian': '+255',
  'Thai': '+66',
  'Tunisian': '+216',
  'Turkish': '+90',
  'Ugandan': '+256',
  'Ukrainian': '+380',
  'Uruguayan': '+598',
  'Venezuelan': '+58',
  'Vietnamese': '+84',
  'Yemeni': '+967',
  'Zimbabwean': '+263',
};

String? dialCodeFor(String? nationality) => kDialCodes[nationality];

/// When the nationality changes, start the phone number with that country's
/// code. Only an empty field, or one that still holds just the previous
/// code (or starts with it), is touched; a number typed in full is kept.
String applyDialCode(String phone, String? oldNationality, String? newNationality) {
  final newCode = dialCodeFor(newNationality);
  if (newCode == null) return phone;
  final t = phone.trim();
  final oldCode = dialCodeFor(oldNationality);
  if (t.isEmpty || t == oldCode) return newCode;
  if (oldCode != null && t.startsWith(oldCode)) return newCode + t.substring(oldCode.length);
  return phone;
}

/// Strips separators and drops the local leading 0 after the country code
/// ("+20 010 1234 5678" -> "+201012345678").
String normalizePhoneFor(String raw, String? nationality) {
  final n = raw.replaceAll(RegExp(r'[\s\-()]'), '');
  final code = dialCodeFor(nationality);
  if (code != null && n.startsWith('${code}0')) return code + n.substring(code.length + 1);
  return n;
}

/// "+20 " for Egyptian, null when the nationality has no code. Shown as a
/// fixed prefix in front of the phone field, which only accepts digits.
String? dialPrefixFor(String? nationality) {
  final code = dialCodeFor(nationality);
  return code == null ? null : '$code ';
}

/// Full number to store: country code + the digits typed, without the local
/// leading 0 ("Egyptian", "01012345678" -> "+201012345678").
String buildPhone(String digits, String? nationality) {
  final d = digits.replaceAll(RegExp(r'[^0-9]'), '');
  final code = dialCodeFor(nationality);
  if (code == null) return d;
  return code + (d.startsWith('0') ? d.substring(1) : d);
}

/// The digits after the country code, for editing a stored number again
/// ("+201012345678", "Egyptian" -> "1012345678").
String localPhone(String stored, String? nationality) {
  final code = dialCodeFor(nationality);
  var s = stored.trim();
  if (code != null && s.startsWith(code)) s = s.substring(code.length);
  return s.replaceAll(RegExp(r'[^0-9]'), '');
}

/// Sets [c] to [text] with the cursor at the end.
void setTextAtEnd(TextEditingController c, String text) {
  c.value = TextEditingValue(text: text, selection: TextSelection.collapsed(offset: text.length));
}
