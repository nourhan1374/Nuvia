import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/api/api_client.dart';
import '../../../../core/models/sleep_mode.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/common.dart';
import '../../../ai_guardians/widgets/journal_sheet.dart';
import '../../logic/mode_insights.dart';
import '../../state/mode_insight_providers.dart';
import 'program_common.dart';
import 'student_exam_calendar.dart';
import 'student_intake_table.dart';

/// Student mode (MR04–MR07), in the order a student uses it: the exam
/// calendar, today's caffeine and water, the nights before exams, and how
/// regular sleep and late screens or caffeine relate to it.
class StudentPanel extends ConsumerWidget {
  const StudentPanel({super.key, required this.mode});
  final SleepMode mode;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(studentInsightProvider);
    // Sleep history comes from MockRepository until the mattress is connected.
    const demoNights = useMockData ? DemoBadge(text: 'Demo nights') : null;

    return Column(
      children: [
        // MR04
        ExamCalendarCard(mode: mode),

        // Caffeine and water log (feeds MR07)
        IntakeTrackerCard(mode: mode),

        // MR06
        ProgramCard(
          icon: Icons.nightlight_round,
          title: 'Nights before exams',
          subtitle: 'Exams in the last 2 weeks',
          color: AppColors.amber,
          badge: s.flags.isEmpty ? demoNights : ChipTag('${s.flags.length} flagged', color: AppColors.amber),
          child: s.flags.isEmpty
              ? const EmptyLine('No short or skipped nights before recent exams.',
                  icon: Icons.check_circle_outline_rounded)
              : Column(
                  children: [
                    for (final f in s.flags) InfoLine(shortDate(f.exam.date), f.reason, color: AppColors.amber),
                    const Hint('Aim for ${StudentInsight.shortNightMin ~/ 60}+ hours before an exam: '
                        'sleep after studying helps you keep what you learned.'),
                  ],
                ),
        ),

        // MR05 + MR07
        ProgramCard(
          icon: Icons.insights_rounded,
          title: 'Sleep patterns',
          subtitle: 'Last ${s.nightsAnalysed} nights${s.inStudyPeriod ? ' · study period' : ''}',
          color: AppColors.lilac,
          action: 'Diary',
          onAction: () => showJournalSheet(context),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (demoNights != null) const Padding(padding: EdgeInsets.only(bottom: 8), child: demoNights),
              Row(
                children: [
                  Expanded(child: Text('Regularity', style: AppText.body(13, color: AppColors.textHi, weight: FontWeight.w700))),
                  ChipTag(s.irregular ? 'Irregular' : 'Steady', color: s.irregular ? AppColors.amber : AppColors.mint),
                ],
              ),
              InfoLine('Bedtime varies by', '± ${s.bedtimeSpreadMin} min'),
              InfoLine('Wake time varies by', '± ${s.wakeSpreadMin} min'),
              if (s.irregular) const Hint('A fixed wake time, even on weekends, steadies the rest.'),
              const SizedBox(height: 10),
              Text('Screens, caffeine & sleep', style: AppText.body(13, color: AppColors.textHi, weight: FontWeight.w700)),
              const SizedBox(height: 4),
              if (s.links.isEmpty)
                Text(
                  s.diaryPairs == 0
                      ? 'Log caffeine above or screen time in the diary on a few days to compare them with your sleep.'
                      : 'A few more logged days needed (${s.diaryPairs} matched so far).',
                  style: AppText.body(12.5, height: 1.4),
                )
              else
                for (final l in s.links)
                  Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Text(l.sentence, style: AppText.body(12.5, height: 1.4))),
            ],
          ),
        ),
      ],
    );
  }
}
