import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../logic/mode_insights.dart';
import '../personalization_providers.dart';
import 'shared_providers.dart';

// ───────────────────────── Athlete ─────────────────────────

final recoveryProvider = Provider<RecoveryEstimate>((ref) {
  final history = ref.watch(baselineHistoryProvider);
  if (history.isEmpty) return const RecoveryEstimate(available: false, nightsToGo: kMinBaselineNights);
  return recoveryFor(history.first, ref.watch(personalBaselineProvider));
});

final trainingLinkProvider = Provider<TrainingLink>((ref) => trainingLink(
      history: ref.watch(baselineHistoryProvider),
      sessions: ref.watch(modeProgramsProvider).training,
      baseline: ref.watch(personalBaselineProvider),
      now: ref.watch(clockProvider)(),
    ));

/// Athlete weekly chart: recovery estimate per night.
final weeklyRecoveryProvider = Provider<List<DayValue>>((ref) => weeklyRecovery(
      ref.watch(baselineHistoryProvider),
      ref.watch(personalBaselineProvider),
      ref.watch(clockProvider)(),
    ));

/// Athlete: today and the next two days, planned from the recovery estimate.
final trainingPlanProvider = Provider<List<PlanDay>>((ref) {
  final programs = ref.watch(modeProgramsProvider);
  return trainingPlan(
    recovery: ref.watch(recoveryProvider),
    link: ref.watch(trainingLinkProvider),
    sessions: programs.training,
    planned: programs.plannedTraining,
    now: ref.watch(clockProvider)(),
  );
});
