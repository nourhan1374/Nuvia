import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/api/providers.dart';
import '../../logic/mode_insights.dart';
import '../personalization_providers.dart';
import 'shared_providers.dart';

// ───────────────────────── Student ─────────────────────────

final studentInsightProvider = Provider<StudentInsight>((ref) => studentInsight(
      history: ref.watch(historyProvider),
      exams: ref.watch(modeProgramsProvider).exams,
      intake: ref.watch(modeProgramsProvider).intake,
      journal: ref.watch(journalProvider),
      now: ref.watch(clockProvider)(),
      sensitivity: ref.watch(modeSensitivityProvider('student')),
    ));
