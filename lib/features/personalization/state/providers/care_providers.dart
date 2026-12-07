import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/api/mock_repository.dart';
import '../../../../core/api/providers.dart';
import '../../logic/mode_insights.dart';
import '../personalization_models.dart';
import '../personalization_providers.dart';
import 'shared_providers.dart';

// ───────────────────────── Standard & Caretaker ─────────────────────────

final standardInsightProvider = Provider<StandardInsight>(
  (ref) => standardInsight(ref.watch(historyProvider), ref.watch(modePrefsProvider('standard')).goalHours),
);

/// CR03: what a caregiver may see about one person — occupancy, bed exits
/// and alerts only, never vitals.
@immutable
class DependentSummary {
  const DependentSummary({
    required this.contact,
    required this.inBed,
    required this.bedExits,
    required this.longestExitMin,
    required this.alerts,
    required this.highPriority,
  });
  final CareContact contact;
  final bool inBed;
  final int bedExits;
  final int longestExitMin;

  /// Attention-level events: bed exits longer than 15 minutes.
  final int alerts;

  /// High Priority events: bed exits longer than 30 minutes.
  final int highPriority;

  /// What the caretaker is told about, given the "Critical alerts only" setting.
  int shownAlerts({required bool criticalOnly}) => criticalOnly ? highPriority : alerts;
}

/// DEMO data until dependents' accounts can share through the backend.
final caretakerOverviewProvider = Provider<List<DependentSummary>>((ref) {
  final contacts = ref.watch(careContactsProvider)['caretaker'] ?? const <CareContact>[];
  final now = ref.watch(clockProvider)();
  return [
    for (final c in contacts)
      if (c.consented)
        () {
          final nights = MockRepository.dependentNights(3, c.id.hashCode.abs() % 97);
          final n = nights.first;
          final exits = bedExitsOf(n);
          final longest = exits.isEmpty ? 0 : exits.map((e) => e.minutes).reduce((a, b) => a > b ? a : b);
          final hour = now.hour;
          return DependentSummary(
            contact: c,
            inBed: hour >= 22 || hour < 7,
            bedExits: n.bedExits,
            longestExitMin: longest,
            alerts: exits.where((e) => e.minutes > 15).length,
            highPriority: exits.where((e) => e.minutes > 30).length,
          );
        }(),
  ];
});
