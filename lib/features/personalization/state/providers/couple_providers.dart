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

/// Per night, over the last [nights] nights (7 or 14).
final disturbanceNightsProvider = Provider.family<List<NightDisturbance>, int>(
  (ref, nights) => disturbanceByNight(ref.watch(historyProvider), ref.watch(partnerHistoryProvider), nights: nights),
);
