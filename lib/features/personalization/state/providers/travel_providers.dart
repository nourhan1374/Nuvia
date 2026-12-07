import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/api/providers.dart';
import '../../logic/mode_insights.dart';
import '../personalization_providers.dart';
import 'shared_providers.dart';

// ───────────────────────── Travel ─────────────────────────

final jetLagPlanProvider = Provider<List<JetLagDay>>((ref) {
  final trip = ref.watch(modeProgramsProvider).trip;
  if (trip == null) return const [];
  final s = ref.watch(scheduleProvider);
  return jetLagPlan(trip, s.bedtime, s.wake);
});

final returnProgressProvider = Provider<ReturnProgress?>((ref) {
  final trip = ref.watch(modeProgramsProvider).trip;
  if (trip == null) return null;
  return returnProgress(
    trip: trip,
    history: ref.watch(historyProvider),
    baseline: ref.watch(personalBaselineProvider),
    now: ref.watch(clockProvider)(),
  );
});

/// Travel weekly chart: adjustment back to the baseline after the trip.
final weeklyAdjustmentProvider = Provider<List<DayValue>>((ref) => weeklyAdjustment(
      ref.watch(historyProvider),
      ref.watch(modeProgramsProvider).trip,
      ref.watch(personalBaselineProvider),
      ref.watch(clockProvider)(),
    ));
