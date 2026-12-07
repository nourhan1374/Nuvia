import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/api/mock_repository.dart';
import '../../../../core/api/providers.dart';
import '../../../../core/models/sleep_night.dart';
import '../../logic/mode_insights.dart';

// ───────────────────────── Couple ─────────────────────────

/// DEMO data for the partner's side (see MockRepository.partnerNights).
final partnerHistoryProvider = Provider<List<SleepNight>>((ref) => MockRepository.partnerNights(14));

final disturbanceProvider = Provider<DisturbanceLink>(
  (ref) => partnerDisturbance(ref.watch(historyProvider), ref.watch(partnerHistoryProvider)),
);
