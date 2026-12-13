import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/providers.dart';
import '../logic/night_summary.dart';
import 'live_alerts_provider.dart';

/// Summary of the most recent recorded night (mock data for now), judged
/// against the person's normal ranges.
final nightSummaryProvider = Provider<NightSummary?>((ref) {
  final nights = ref.watch(historyProvider);
  if (nights.isEmpty) return null;
  return NightSummary.from(nights.first, ref.watch(normalRangesProvider), history: nights.skip(1).toList());
});

/// Whether the summary card is folded. Kept while the app is open, so it
/// stays folded when switching tabs.
final summaryCollapsedProvider = StateProvider<bool>((ref) => false);
