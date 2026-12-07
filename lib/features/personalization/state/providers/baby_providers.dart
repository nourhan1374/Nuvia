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
  if (!ref.watch(modeProgramsProvider).baby.setupComplete) return null; // MR27
  final nights = ref.watch(childHistoryProvider);
  return nights.isEmpty ? null : childNightOf(nights.first);
});

/// MR28: wakings and bed exits the parent is told about.
final babyNoticesProvider = Provider<List<ModeNotice>>((ref) {
  final plan = ref.watch(modeProgramsProvider).baby;
  final nights = ref.watch(childHistoryProvider);
  if (!plan.setupComplete || nights.isEmpty) return const [];
  final night = nights.first;
  final child = childNightOf(night);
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
  final exitTimes = bedExitsOf(night).map((e) => e.leftAt).toSet();
  return [
    for (final t in child.wakeTimes)
      ModeNotice(
        at: t,
        title: exitTimes.contains(t) ? '$name left the bed' : '$name woke up',
        body: 'At ${hhmm(t)} on their own bed.',
        recipients: ['You', ...second],
        heldReason: held(t, exitTimes.contains(t) ? plan.notifyBedExits : plan.notifyWakings),
      ),
  ];
});

final parentDisruptionProvider = Provider<ParentDisruption>(
  (ref) => parentDisruption(ref.watch(baselineHistoryProvider), ref.watch(personalBaselineProvider)),
);
