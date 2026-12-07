import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/api/providers.dart';
import '../../../../core/models/sleep_night.dart';
import '../../logic/mode_insights.dart';
import '../mode_programs.dart';
import '../personalization_providers.dart';
import 'shared_providers.dart';

// ───────────────────────── Shift worker ─────────────────────────

final shiftInsightProvider = Provider<ShiftInsight>((ref) => shiftInsight(
      history: ref.watch(historyProvider),
      shifts: ref.watch(modeProgramsProvider).shifts,
      goalHours: ref.watch(modePrefsProvider('shift')).goalHours,
      now: ref.watch(clockProvider)(),
      preShiftNap: modeSettingOn(ref, 'shift', 'Pre-shift nap'),
      labels: ref.watch(modeProgramsProvider).sleepLabels,
    ));

/// Shift: the last sessions with how each is classified (corrections included).
final recentSessionsProvider = Provider<List<(SleepNight, SleepContext, bool)>>((ref) {
  final labels = ref.watch(modeProgramsProvider).sleepLabels;
  return [
    for (final n in ref.watch(historyProvider).take(7))
      (n, SleepContext.of(n, labels), labels.containsKey(sleepKey(n.bedtime))),
  ];
});
