import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/api/providers.dart';
import '../../logic/mode_insights.dart';
import '../personalization_providers.dart';
import 'shared_providers.dart';

// ───────────────────────── Event-based mode suggestion ─────────────────────────

/// A mode switch suggested by an exam, trip or rota the user entered. Only a
/// suggestion: switching happens when the user taps it.
final eventSuggestionProvider = Provider<EventSuggestion?>((ref) {
  if (ref.watch(userProvider).isDoctor) return null;
  return eventModeSuggestion(
    activeModeId: ref.watch(activeModeIdProvider),
    programs: ref.watch(modeProgramsProvider),
    now: ref.watch(clockProvider)(),
  );
});
