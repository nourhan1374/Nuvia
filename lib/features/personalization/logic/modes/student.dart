import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../../core/models/guardian.dart';
import '../../../../core/models/sleep_night.dart';
import '../../state/mode_programs.dart';
import '../baseline.dart';
import '../schedule_math.dart';

// ───────────────────────── Student (MR04–MR07) ─────────────────────────

/// A night before an exam that was too short or not recorded (MR06).
@immutable
class PreExamFlag {
  const PreExamFlag(this.exam, this.sleptMin);
  final ExamEntry exam;

  /// Null = no sleep was recorded that night (skipped or away from the mattress).
  final int? sleptMin;

  String get reason => sleptMin == null
      ? 'No sleep recorded before ${exam.title}'
      : 'Only ${sleptMin! ~/ 60}h ${sleptMin! % 60}m before ${exam.title}';
}

/// A diary habit compared with the following night's score (MR07).
@immutable
class DiaryLink {
  const DiaryLink({required this.habit, required this.withHabit, required this.withoutHabit, required this.pairs});
  final String habit;
  final double withHabit;
  final double withoutHabit;
  final int pairs;

  double get difference => withHabit - withoutHabit;

  String get sentence {
    final d = difference.abs().round();
    if (d < 3) return 'Your score was about the same on nights after $habit.';
    final dir = difference < 0 ? 'lower' : 'higher';
    return 'After $habit your sleep score averaged $d points $dir. This is a possible association, not a proven cause.';
  }
}

@immutable
class StudentInsight {
  const StudentInsight({
    required this.nextExam,
    required this.daysToExam,
    required this.inStudyPeriod,
    required this.bedtimeSpreadMin,
    required this.wakeSpreadMin,
    required this.irregular,
    required this.nightsAnalysed,
    required this.flags,
    required this.links,
    required this.diaryPairs,
  });

  final ExamEntry? nextExam;
  final int? daysToExam;

  /// An exam or deadline is within the next 14 days (or was in the last 2).
  final bool inStudyPeriod;
  final int bedtimeSpreadMin;
  final int wakeSpreadMin;

  /// MR05: bedtime or wake time vary too much.
  final bool irregular;
  final int nightsAnalysed;
  final List<PreExamFlag> flags;
  final List<DiaryLink> links;
  final int diaryPairs;

  static const studyWindowDays = 14;
  static const shortNightMin = 6 * 60;

  /// Diary days needed on each side before a habit is compared.
  static const minPairsEachSide = 2;
}

int _spread(List<int> minutes) {
  if (minutes.length < 2) return 0;
  final mean = minutes.reduce((a, b) => a + b) / minutes.length;
  final v = minutes.fold<double>(0, (a, m) => a + (m - mean) * (m - mean)) / minutes.length;
  return math.sqrt(v).round();
}

StudentInsight studentInsight({
  required List<SleepNight> history,
  required List<ExamEntry> exams,
  required List<JournalEntry> journal,
  required DateTime now,
  AlertSensitivity sensitivity = AlertSensitivity.standard,
}) {
  final today = dayOnly(now);
  final upcoming = [
    for (final e in exams)
      if (!dayOnly(e.date).isBefore(today)) e
  ]..sort((a, b) => a.date.compareTo(b.date));
  final next = upcoming.isEmpty ? null : upcoming.first;
  final daysTo = next == null ? null : dayOnly(next.date).difference(today).inDays;
  final inStudy = exams.any((e) {
    final d = dayOnly(e.date).difference(today).inDays;
    return d <= StudentInsight.studyWindowDays && d >= -2;
  });

  // MR05: regularity over the last week.
  final week = history.take(7).toList();
  final beds = [for (final n in week) eveningMinutes(n.bedtime.hour * 60 + n.bedtime.minute)];
  final wakes = [for (final n in week) eveningMinutes(n.wakeTime.hour * 60 + n.wakeTime.minute)];
  final bedSpread = _spread(beds);
  final wakeSpread = _spread(wakes);
  final limit = (18 * sensitivity.k).round(); // 45 min at Standard
  final irregular = week.length >= 3 && (bedSpread > limit || wakeSpread > limit);

  // MR06: the night that ended on an exam morning, for exams in the last 14 days or today.
  final flags = <PreExamFlag>[];
  for (final e in exams) {
    final d = dayOnly(e.date);
    final ago = today.difference(d).inDays;
    if (ago < 0 || ago > 14) continue;
    final night = history.where((n) => dayOnly(n.date) == d);
    if (night.isEmpty) {
      flags.add(PreExamFlag(e, null));
    } else if (night.first.durationMin < StudentInsight.shortNightMin) {
      flags.add(PreExamFlag(e, night.first.durationMin));
    }
  }

  // MR07: diary entry on day D ↔ the night that ended on D + 1.
  final pairs = <(JournalEntry, SleepNight)>[];
  for (final j in journal) {
    final morning = dayOnly(j.date).add(const Duration(days: 1));
    final night = history.where((n) => dayOnly(n.date) == morning);
    if (night.isNotEmpty) pairs.add((j, night.first));
  }
  DiaryLink? link(String habit, bool Function(JournalEntry) has) {
    final yes = [
      for (final p in pairs)
        if (has(p.$1)) p.$2.score.toDouble()
    ];
    final no = [
      for (final p in pairs)
        if (!has(p.$1)) p.$2.score.toDouble()
    ];
    if (yes.length < StudentInsight.minPairsEachSide || no.length < StudentInsight.minPairsEachSide) return null;
    double avg(List<double> l) => l.reduce((a, b) => a + b) / l.length;
    return DiaryLink(habit: habit, withHabit: avg(yes), withoutHabit: avg(no), pairs: pairs.length);
  }

  return StudentInsight(
    nextExam: next,
    daysToExam: daysTo,
    inStudyPeriod: inStudy,
    bedtimeSpreadMin: bedSpread,
    wakeSpreadMin: wakeSpread,
    irregular: irregular,
    nightsAnalysed: week.length,
    flags: flags,
    links: [
      if (link('an hour or more of late screens', (j) => j.screenMin >= 60) case final l?) l,
      if (link('2 or more caffeinated drinks', (j) => j.caffeineCups >= 2) case final l?) l,
    ],
    diaryPairs: pairs.length,
  );
}
