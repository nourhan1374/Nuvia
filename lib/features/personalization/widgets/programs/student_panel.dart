import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/models/sleep_mode.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/common.dart';
import '../../../ai_guardians/widgets/journal_sheet.dart';
import '../../logic/mode_insights.dart';
import '../../state/mode_insight_providers.dart';
import '../../state/mode_programs.dart';
import '../../state/personalization_providers.dart';
import 'program_common.dart';

/// Student mode (MR04–MR07): exam dates, schedule regularity, short nights
/// before exams and how late screens / caffeine relate to sleep.
class StudentPanel extends ConsumerWidget {
  const StudentPanel({super.key, required this.mode});
  final SleepMode mode;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final exams = ref.watch(modeProgramsProvider).exams;
    final s = ref.watch(studentInsightProvider);
    final accent = mode.colors.first;
    final today = dayOnly(DateTime.now());

    return Column(
      children: [
        // MR04
        ProgramCard(
          icon: Icons.event_note_rounded,
          title: 'Exams & deadlines',
          subtitle: s.inStudyPeriod ? 'Study period: sleep is protected' : 'Add dates to plan around them',
          color: accent,
          action: 'Add',
          onAction: () => _addExam(context, ref, accent),
          child: exams.isEmpty
              ? const EmptyLine('No exams yet. Add one to get a countdown and pre-exam sleep tips.',
                  icon: Icons.school_rounded)
              : Column(
                  children: [
                    for (final e in exams)
                      _ExamRow(
                        exam: e,
                        days: dayOnly(e.date).difference(today).inDays,
                        accent: accent,
                        onDelete: () {
                          ref.read(modeProgramsProvider.notifier).removeExam(e.id);
                          showNuviaSnack(context, '${e.title} removed', icon: Icons.delete_outline_rounded);
                        },
                      ),
                  ],
                ),
        ),

        // MR05
        ProgramCard(
          icon: Icons.schedule_rounded,
          title: 'Schedule regularity',
          subtitle: 'Last ${s.nightsAnalysed} nights${s.inStudyPeriod ? ' · study period' : ''}',
          color: AppColors.sky,
          badge: ChipTag(s.irregular ? 'Irregular' : 'Steady', color: s.irregular ? AppColors.amber : AppColors.mint),
          child: Column(
            children: [
              InfoLine('Bedtime varies by', '± ${s.bedtimeSpreadMin} min'),
              InfoLine('Wake time varies by', '± ${s.wakeSpreadMin} min'),
              Hint(s.irregular
                  ? 'Irregular sleep times make it harder to focus. Try a fixed wake time, even on weekends.'
                  : 'Your sleep times are steady. Keep it up through exams.'),
            ],
          ),
        ),

        // MR06
        ProgramCard(
          icon: Icons.warning_amber_rounded,
          title: 'Nights before exams',
          color: AppColors.amber,
          badge: s.flags.isEmpty ? null : ChipTag('${s.flags.length} flagged', color: AppColors.amber),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (s.flags.isEmpty)
                const EmptyLine('No short or skipped nights before recent exams.',
                    icon: Icons.check_circle_outline_rounded)
              else
                for (final f in s.flags) InfoLine(shortDate(f.exam.date), f.reason, color: AppColors.amber),
              const SizedBox(height: 8),
              Text('Protecting sleep in exam weeks',
                  style: AppText.body(12.5, color: AppColors.textHi, weight: FontWeight.w700)),
              const Hint('• Stop new material 1 hour before bed and review lightly instead.\n'
                  '• Sleep at least ${StudentInsight.shortNightMin ~/ 60} hours before an exam — all-nighters hurt recall.\n'
                  '• No caffeine in the 6 hours before bed.'),
            ],
          ),
        ),

        // MR07
        ProgramCard(
          icon: Icons.phone_iphone_rounded,
          title: 'Screens, caffeine & sleep',
          subtitle: 'From your lifestyle diary',
          color: AppColors.lilac,
          action: 'Log today',
          onAction: () => showJournalSheet(context),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (s.links.isEmpty)
                EmptyLine(
                  s.diaryPairs == 0
                      ? 'Fill in the diary on a few days to see how late screens and caffeine relate to your sleep.'
                      : 'Need a few more diary days (${s.diaryPairs} matched so far) to compare.',
                  icon: Icons.edit_note_rounded,
                )
              else
                for (final l in s.links)
                  Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Text(l.sentence, style: AppText.body(13, height: 1.4))),
              if (!s.inStudyPeriod && s.links.isNotEmpty)
                const Hint('Based on all diary days, since no study period is active.'),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _addExam(BuildContext context, WidgetRef ref, Color accent) async {
    final title = TextEditingController();
    var date = DateTime.now().add(const Duration(days: 7));
    var deadline = false;
    final saved = await showNuviaSheet<bool>(
      context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SheetHandle(),
              const SizedBox(height: 16),
              Text('Add a date', style: AppText.display(20)),
              const SizedBox(height: 14),
              SegmentedPill(
                options: const ['Exam', 'Deadline'],
                index: deadline ? 1 : 0,
                onChanged: (i) => setState(() => deadline = i == 1),
              ),
              const SizedBox(height: 14),
              NuviaTextField(
                controller: title,
                label: deadline ? 'What is due?' : 'Subject',
                icon: deadline ? Icons.assignment_rounded : Icons.menu_book_rounded,
                textCapitalization: TextCapitalization.sentences,
              ),
              const SizedBox(height: 12),
              OutlineButtonX(
                label: shortDate(date),
                icon: Icons.calendar_today_rounded,
                color: accent,
                onPressed: () async {
                  final now = DateTime.now();
                  final d = await pickDate(ctx,
                      initial: date,
                      first: now.subtract(const Duration(days: 14)),
                      last: now.add(const Duration(days: 365)),
                      accent: accent);
                  if (d != null) setState(() => date = d);
                },
              ),
              const SizedBox(height: 18),
              GradientButton(
                  label: 'Save',
                  icon: Icons.check_rounded,
                  gradient: mode.gradient,
                  onPressed: () => Navigator.pop(ctx, true)),
            ],
          ),
        ),
      ),
    );
    if (saved == true) {
      ref.read(modeProgramsProvider.notifier).addExam(title.text, date, deadline: deadline);
      if (context.mounted) showNuviaSnack(context, '${deadline ? 'Deadline' : 'Exam'} added for ${shortDate(date)}');
    }
    Future<void>.delayed(const Duration(milliseconds: 600), title.dispose); // after the sheet's close animation
  }
}

class _ExamRow extends StatelessWidget {
  const _ExamRow({required this.exam, required this.days, required this.accent, required this.onDelete});
  final ExamEntry exam;
  final int days;
  final Color accent;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final past = days < 0;
    final when = past
        ? 'Done'
        : days == 0
            ? 'Today'
            : days == 1
                ? 'Tomorrow'
                : 'In $days days';
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Icon(exam.isDeadline ? Icons.assignment_rounded : Icons.menu_book_rounded,
              size: 18, color: past ? AppColors.textLow : accent),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(exam.title,
                    style:
                        AppText.body(14, color: past ? AppColors.textLow : AppColors.textHi, weight: FontWeight.w700)),
                Text(shortDate(exam.date), style: AppText.body(12)),
              ],
            ),
          ),
          ChipTag(when,
              color: past
                  ? AppColors.textLow
                  : days <= 3
                      ? AppColors.amber
                      : accent),
          IconButton(
            tooltip: 'Remove',
            onPressed: onDelete,
            icon: const Icon(Icons.close_rounded, size: 18, color: AppColors.textLow),
          ),
        ],
      ),
    );
  }
}
