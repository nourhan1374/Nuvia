// Pure analysis for the Personalization module: no widgets, no providers.
// Unit tested in test/personalization/.
//
// baseline.dart  personal baseline and alert sensitivity (all modes)
// sleep_balance.dart  sleep debt and best bedtime over the last week (all modes)
// weekly.dart    shared pieces of the 7-day charts
// modes/         one file per mode, plus event-based mode suggestions
export 'baseline.dart';
export 'modes/athlete.dart';
export 'modes/baby.dart';
export 'modes/couple.dart';
export 'modes/elderly.dart';
export 'modes/event_suggestion.dart';
export 'modes/shift.dart';
export 'modes/student.dart';
export 'modes/travel.dart';
export 'sleep_balance.dart';
export 'weekly.dart';
