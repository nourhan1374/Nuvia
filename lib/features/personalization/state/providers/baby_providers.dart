import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/api/mock_repository.dart';
import '../../../../core/api/providers.dart';
import '../../../../core/models/sleep_night.dart';
import '../../../../core/widgets/common.dart';
import '../../logic/mode_insights.dart';
import '../personalization_models.dart';
import '../personalization_providers.dart';
import 'shared_providers.dart';

// ───────────────────────── Baby / Parent ─────────────────────────

/// DEMO data for the child's own bed (see MockRepository.childNights).
final childHistoryProvider = Provider<List<SleepNight>>((ref) => MockRepository.childNights(7));

final childNightProvider = Provider<ChildNight?>((ref) {
  final nights = ref.watch(childNightsProvider);
  return nights.isEmpty ? null : nights.first;
});

/// The child's last nights, newest first. Empty until the bed setup is
/// complete (MR27).
final childNightsProvider = Provider<List<ChildNight>>((ref) {
  if (!ref.watch(modeProgramsProvider).baby.setupComplete) return const [];
  return [for (final n in ref.watch(childHistoryProvider)) childNightOf(n)];
});

/// MR28: wakings and bed exits the parent is told about, for last night.
final babyNoticesProvider = Provider<List<ModeNotice>>((ref) => ref.watch(babyNoticesForNightProvider(0)));

/// The same for night [index] (0 = last night).
final babyNoticesForNightProvider = Provider.family<List<ModeNotice>, int>((ref, index) {
  final plan = ref.watch(modeProgramsProvider).baby;
  final nights = ref.watch(childNightsProvider);
  if (index < 0 || index >= nights.length) return const [];
  final child = nights[index];
  final s = ref.watch(scheduleProvider);
  final quiet = modeSettingOn(ref, 'baby', 'Quiet-hours alerts');
  final second = [
    for (final c in ref.watch(careContactsProvider)['baby'] ?? const <CareContact>[])
      if (modeSettingOn(ref, 'baby', 'Second-parent access') && c.receives(CareNotice.wakings)) c.name,
  ];
  String? held(DateTime at, bool wanted) {
    if (!wanted) return 'Turned off';
    if (quiet && !inWindow(TimeOfDay.fromDateTime(at), s.bedtime, s.wake)) return 'Outside your night hours';
    return null;
  }

  final name = plan.childName.trim();
  return [
    for (final t in child.wakeTimes)
      ModeNotice(
        at: t,
        title: child.exitTimes.contains(t) ? '$name left the bed' : '$name woke up',
        body: 'At ${hhmm(t)} on their own bed.',
        recipients: ['You', ...second],
        heldReason: held(t, child.exitTimes.contains(t) ? plan.notifyBedExits : plan.notifyWakings),
      ),
  ];
});

/// MR29: the parent's own wake-ups on each of the last 7 nights, newest first.
final parentWeekProvider = Provider<List<(DateTime, int)>>((ref) => [
      for (final n in ref.watch(baselineHistoryProvider).take(7))
        (DateTime(n.date.year, n.date.month, n.date.day), wakeUpsOf(n)),
    ]);

final parentDisruptionProvider = Provider<ParentDisruption>(
  (ref) => parentDisruption(ref.watch(baselineHistoryProvider), ref.watch(personalBaselineProvider)),
);
