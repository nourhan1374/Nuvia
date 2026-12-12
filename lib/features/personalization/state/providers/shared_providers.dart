import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/api/providers.dart';
import '../../../../core/models/sleep_night.dart';
import '../../logic/mode_insights.dart';
import '../personalization_models.dart';
import '../personalization_providers.dart';

// Shared by every mode: the clock, per-mode preferences, alert sensitivity,
// the personal baseline and the notices modes create.

/// The clock, so tests can fix "now".
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

/// Preferences (goal + toggles) for [modeId], saved or default.
final modePrefsProvider = Provider.family<ModePreferences, String>((ref, modeId) {
  final mode = modeById(ref.watch(modesProvider), modeId);
  return ref.watch(modePreferencesProvider)[modeId] ?? ModePreferences.defaultsFor(mode);
});

/// Whether [setting] is switched on for [modeId] (watched, so callers rebuild).
bool modeSettingOn(Ref ref, String modeId, String setting) => ref.watch(modePrefsProvider(modeId)).isOn(setting);

/// SR18: each mode's alert sensitivity.
final modeSensitivityProvider = Provider.family<AlertSensitivity, String>((ref, id) => AlertSensitivity.forMode(id));

// ───────────────────────── Baseline ─────────────────────────

/// History the baseline may learn from (travel nights removed, MR18).
final baselineHistoryProvider = Provider<List<SleepNight>>((ref) {
  final programs = ref.watch(modeProgramsProvider);
  return baselineNights(ref.watch(historyProvider), trip: programs.trip, pastTrips: programs.pastTrips);
});

/// Nights left out of the baseline because of a trip.
final excludedTravelNightsProvider = Provider<int>(
  (ref) => ref.watch(historyProvider).length - ref.watch(baselineHistoryProvider).length,
);

final personalBaselineProvider = Provider<PersonalBaseline>(
  (ref) => PersonalBaseline.compute(ref.watch(baselineHistoryProvider)),
);

// ───────────────────────── Weekly sleep balance ─────────────────────────

/// Sleep debt and best bedtime over the last week, against the active mode's
/// goal. Shown in every mode (it used to belong to the removed Standard mode).
final sleepBalanceProvider = Provider<SleepBalance>((ref) => sleepBalanceFor(ref, ref.watch(sleepGoalProvider)));

/// The same balance against a given goal (a mode's own goal in its space).
SleepBalance sleepBalanceFor(Ref ref, double goalHours) => sleepBalance(ref.watch(historyProvider), goalHours);

// ───────────────────────── Notices (what would be sent) ─────────────────────────

/// A notification the mode created. Delivery needs the push backend, so the
/// UI shows these as "would be sent" rather than claiming they were sent.
@immutable
class ModeNotice {
  const ModeNotice(
      {required this.at, required this.title, required this.body, this.recipients = const [], this.heldReason});
  final DateTime at;
  final String title;
  final String body;
  final List<String> recipients;

  /// Why it was not sent (outside notification hours, nobody accepted, off).
  final String? heldReason;

  bool get wouldSend => heldReason == null;
}
