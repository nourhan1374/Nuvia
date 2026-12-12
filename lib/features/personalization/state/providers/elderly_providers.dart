import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/widgets/common.dart';
import '../../logic/mode_insights.dart';
import '../personalization_models.dart';
import '../personalization_providers.dart';
import 'shared_providers.dart';

// ───────────────────────── Elderly ─────────────────────────

final elderlyInsightProvider = Provider<ElderlyInsight>((ref) => elderlyInsight(
      history: ref.watch(baselineHistoryProvider),
      baseline: ref.watch(personalBaselineProvider),
      plan: ref.watch(modeProgramsProvider).elderly,
      sensitivity: ref.watch(modeSensitivityProvider('elderly')),
    ));

/// MR24–MR26 / CR02: caregiver notifications from last night.
final elderlyNoticesProvider = Provider<List<ModeNotice>>((ref) => ref.watch(elderlyNoticesForNightProvider(0)));

/// The same for night [index] of the history (0 = last night). Unusual
/// activity (MR25) is about the latest nights, so it is only part of night 0.
final elderlyNoticesForNightProvider = Provider.family<List<ModeNotice>, int>((ref, index) {
  final history = ref.watch(baselineHistoryProvider);
  if (index < 0 || index >= history.length) return const [];
  final plan = ref.watch(modeProgramsProvider).elderly;
  final insight = ref.watch(elderlyInsightProvider);
  final contacts = ref.watch(careContactsProvider)['elderly'] ?? const <CareContact>[];
  final enabled = modeSettingOn(ref, 'elderly', 'Notify family on long bed exit');

  List<String> to(CareNotice n) => [
        for (final c in contacts)
          if (c.receives(n)) c.name
      ];
  String? held(List<String> recipients, {bool needsSetting = true}) {
    if (needsSetting && !enabled) return 'Turned off in mode settings';
    if (recipients.isEmpty) return 'No caregiver has accepted this notification';
    return null;
  }

  final notices = <ModeNotice>[];
  for (final e in bedExitsOf(history[index])) {
    if (e.minutes <= plan.noReturnMin) continue;
    final inHours = inWindow(TimeOfDay.fromDateTime(e.leftAt), plan.notifyFrom, plan.notifyUntil);
    final r = to(CareNotice.noReturn);
    notices.add(ModeNotice(
      at: e.leftAt,
      title: 'Not back in bed after ${plan.noReturnMin} min',
      body: 'Left bed at ${hhmm(e.leftAt)}, back after ${e.minutes} min.',
      recipients: r,
      heldReason: inHours ? held(r) : 'Outside notification hours (${tod(plan.notifyFrom)}–${tod(plan.notifyUntil)})',
    ));
  }
  if (index == 0) {
    for (final f in insight.flags) {
      final r = to(CareNotice.unusualActivity);
      notices.add(ModeNotice(
        at: history.first.wakeTime,
        title: f.title,
        body: f.evidence,
        recipients: r,
        heldReason: held(r, needsSetting: false),
      ));
    }
  }
  return notices;
});

/// Elderly weekly chart: bed exits per night.
final weeklyBedExitsProvider = Provider<List<DayValue>>(
  (ref) => weeklyBedExits(ref.watch(baselineHistoryProvider), ref.watch(clockProvider)()),
);
