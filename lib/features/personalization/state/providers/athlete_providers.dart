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

/// The recovery estimate of the night before last, to show the change.
final previousRecoveryProvider = Provider<RecoveryEstimate?>((ref) {
  final history = ref.watch(baselineHistoryProvider);
  if (history.length < 2) return null;
  final r = recoveryFor(history[1], ref.watch(personalBaselineProvider));
  return r.available ? r : null;
});

/// Training load per day and the recovery of the night after it, for the
/// last [days] days (7 or 14).
final loadRecoveryProvider = Provider.family<List<LoadDay>, int>((ref, days) => loadAndRecovery(
      history: ref.watch(baselineHistoryProvider),
      sessions: ref.watch(modeProgramsProvider).training,
      baseline: ref.watch(personalBaselineProvider),
      now: ref.watch(clockProvider)(),
      days: days,
    ));
