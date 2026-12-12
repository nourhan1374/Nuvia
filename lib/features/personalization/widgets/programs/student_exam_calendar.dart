import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/models/sleep_mode.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/common.dart';
import '../../logic/mode_insights.dart';
import '../../state/mode_insight_providers.dart';
import '../../state/mode_programs.dart';
import '../../state/personalization_providers.dart';
import 'program_common.dart';

/// Student mode (MR04): the exams and deadlines the student entered, on a
/// month calendar with the selected day's list and the next ones coming up.
/// Everything is drawn from the saved entries, so adding, editing or removing
/// one updates the calendar at once.
class ExamCalendarCard extends ConsumerStatefulWidget {
  const ExamCalendarCard({super.key, required this.mode});
  final SleepMode mode;

  static const examColor = AppColors.pink;
  static const deadlineColor = AppColors.amber;

  @override
  ConsumerState<ExamCalendarCard> createState() => _ExamCalendarCardState();
}

class _ExamCalendarCardState extends ConsumerState<ExamCalendarCard> {
  DateTime? _month; // first day of the month on show
  DateTime? _selected;

  DateTime get _today => dayOnly(ref.read(clockProvider)());

  void _show(DateTime day) => setState(() {
        _selected = dayOnly(day);
        _month = DateTime(day.year, day.month);
      });

  void _moveMonth(int by) => setState(() => _month = DateTime(_month!.year, _month!.month + by));

  @override
  Widget build(BuildContext context) {
    final today = dayOnly(ref.watch(clockProvider)());
    _month ??= DateTime(today.year, today.month);
    _selected ??= today;
    final month = _month!;
    final selected = _selected!;

    final exams = ref.watch(modeProgramsProvider).exams;
    final s = ref.watch(studentInsightProvider);
    final byDay = examsByDay(exams);
    final upcoming = [
      for (final e in exams)
        if (!dayOnly(e.date).isBefore(today)) e
    ]..sort((a, b) => a.date.compareTo(b.date));
    final onDay = byDay[selected] ?? const <ExamEntry>[];
    final accent = widget.mode.colors.first;

    return ProgramCard(
      icon: Icons.event_note_rounded,
      title: 'Exam schedule',
      subtitle: exams.isEmpty
          ? 'Add exams and deadlines to plan around them'
          : '${upcoming.length} coming up${s.inStudyPeriod ? ' · study period' : ''}',
      color: accent,
      action: 'Add',
      onAction: () => _edit(date: selected.isBefore(today) ? null : selected),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _monthHeader(month, today, accent),
          const SizedBox(height: 4),
          _weekdayRow(),
          const SizedBox(height: 2),
          _grid(month, today, selected, byDay, accent),
          const SizedBox(height: 6),
          _legend(),
          const SizedBox(height: 10),
          Container(height: 1, color: Colors.white.withValues(alpha: 0.07)),
          const SizedBox(height: 10),
          _dayAgenda(selected, today, onDay, accent),
          if (upcoming.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text('COMING UP', style: AppText.label),
            const SizedBox(height: 6),
            for (final e in upcoming.take(4)) _upcomingRow(e, today, accent),
            if (upcoming.length > 4)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text('+ ${upcoming.length - 4} more later', style: AppText.body(11.5, color: AppColors.textLow)),
              ),
          ] else if (exams.isEmpty) ...[
            const SizedBox(height: 4),
            const EmptyLine('No exams yet. Tap a day, then Add, to get a countdown and pre-exam sleep help.',
                icon: Icons.school_rounded),
          ],
        ],
      ),
    );
  }

  Widget _monthHeader(DateTime month, DateTime today, Color accent) {
    final isCurrent = month.year == today.year && month.month == today.month;
    return Row(
      children: [
        IconButton(
          key: const ValueKey('cal-prev'),
          tooltip: 'Previous month',
          visualDensity: VisualDensity.compact,
          onPressed: () => _moveMonth(-1),
          icon: const Icon(Icons.chevron_left_rounded, color: AppColors.textMid),
        ),
        Expanded(
          child: Text('${_monthLong[month.month - 1]} ${month.year}',
              key: const ValueKey('cal-month'),
              textAlign: TextAlign.center,
              style: AppText.body(14, color: AppColors.textHi, weight: FontWeight.w700)),
        ),
        if (!isCurrent)
          TextButton(
            onPressed: () => _show(today),
            style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
            child: Text('Today', style: AppText.body(12, color: accent, weight: FontWeight.w700)),
          ),
        IconButton(
          key: const ValueKey('cal-next'),
          tooltip: 'Next month',
          visualDensity: VisualDensity.compact,
          onPressed: () => _moveMonth(1),
          icon: const Icon(Icons.chevron_right_rounded, color: AppColors.textMid),
        ),
      ],
    );
  }

  Widget _weekdayRow() => Row(
        children: [
          for (final d in const ['M', 'T', 'W', 'T', 'F', 'S', 'S'])
            Expanded(
              child: Text(d,
                  textAlign: TextAlign.center, style: AppText.body(11, color: AppColors.textLow, weight: FontWeight.w700)),
            ),
        ],
      );

  Widget _grid(DateTime month, DateTime today, DateTime selected, Map<DateTime, List<ExamEntry>> byDay, Color accent) {
    final cells = monthGrid(month);
    return Column(
      children: [
        for (var w = 0; w < cells.length ~/ 7; w++)
          Row(
            children: [
              for (final day in cells.sublist(w * 7, w * 7 + 7))
                Expanded(
                  child: day == null
                      ? const SizedBox(height: 42)
                      : _DayCell(
                          day: day,
                          entries: byDay[day] ?? const [],
                          isToday: day == today,
                          isSelected: day == selected,
                          isPast: day.isBefore(today),
                          accent: accent,
                          onTap: () => setState(() => _selected = day),
                        ),
                ),
            ],
          ),
      ],
    );
  }

  Widget _legend() => Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          _legendDot(ExamCalendarCard.examColor, 'Exam'),
          const SizedBox(width: 16),
          _legendDot(ExamCalendarCard.deadlineColor, 'Deadline'),
        ],
      );

  Widget _legendDot(Color c, String label) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(width: 7, height: 7, decoration: BoxDecoration(color: c, shape: BoxShape.circle)),
          const SizedBox(width: 5),
          Text(label, style: AppText.body(11, color: AppColors.textLow)),
        ],
      );

  Widget _dayAgenda(DateTime day, DateTime today, List<ExamEntry> entries, Color accent) {
    final label = day == today ? 'Today · ${shortDate(day)}' : shortDate(day);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(label,
                  key: const ValueKey('cal-selected-day'),
                  style: AppText.body(13, color: AppColors.textHi, weight: FontWeight.w700)),
            ),
            if (entries.isNotEmpty)
              Text('${entries.length} ${entries.length == 1 ? 'entry' : 'entries'}',
                  style: AppText.body(11.5, color: AppColors.textLow)),
          ],
        ),
        const SizedBox(height: 4),
        if (entries.isEmpty)
          Row(
            children: [
              Expanded(child: Text('Nothing planned for this day.', style: AppText.body(12.5))),
              if (!day.isBefore(today.subtract(const Duration(days: 14))))
                TextButton.icon(
                  key: const ValueKey('cal-add-on-day'),
                  onPressed: () => _edit(date: day),
                  icon: Icon(Icons.add_rounded, size: 16, color: accent),
                  label: Text('Add here', style: AppText.body(12.5, color: accent, weight: FontWeight.w700)),
                ),
            ],
          )
        else
          for (final e in entries) _entryRow(e, accent),
      ],
    );
  }

  Widget _entryRow(ExamEntry e, Color accent) {
    final c = e.isDeadline ? ExamCalendarCard.deadlineColor : ExamCalendarCard.examColor;
    return InkWell(
      key: ValueKey('exam-${e.id}'),
      borderRadius: BorderRadius.circular(12),
      onTap: () => _edit(existing: e),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            Container(width: 4, height: 30, decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(2))),
            const SizedBox(width: 10),
            Icon(e.isDeadline ? Icons.assignment_rounded : Icons.menu_book_rounded, size: 17, color: c),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(e.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.body(13.5, color: AppColors.textHi, weight: FontWeight.w700)),
                  Text(e.isDeadline ? 'Deadline · tap to edit' : 'Exam · tap to edit', style: AppText.body(11)),
                ],
              ),
            ),
            IconButton(
              key: ValueKey('exam-remove-${e.id}'),
              tooltip: 'Remove',
              visualDensity: VisualDensity.compact,
              onPressed: () => _remove(e),
              icon: const Icon(Icons.close_rounded, size: 18, color: AppColors.textLow),
            ),
          ],
        ),
      ),
    );
  }

  Widget _upcomingRow(ExamEntry e, DateTime today, Color accent) {
    final days = dayOnly(e.date).difference(today).inDays;
    final when = days == 0
        ? 'Today'
        : days == 1
            ? 'Tomorrow'
            : 'In $days days';
    final c = e.isDeadline ? ExamCalendarCard.deadlineColor : ExamCalendarCard.examColor;
    return InkWell(
      key: ValueKey('upcoming-${e.id}'),
      borderRadius: BorderRadius.circular(10),
      onTap: () => _show(e.date),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(
          children: [
            SizedBox(width: 86, child: Text(shortDate(e.date), style: AppText.body(12, color: AppColors.textMid))),
            Container(width: 7, height: 7, decoration: BoxDecoration(color: c, shape: BoxShape.circle)),
            const SizedBox(width: 8),
            Expanded(
              child: Text(e.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.body(13, color: AppColors.textHi, weight: FontWeight.w600)),
            ),
            ChipTag(when, color: days <= 3 ? AppColors.amber : accent),
          ],
        ),
      ),
    );
  }

  void _remove(ExamEntry e) {
    final notifier = ref.read(modeProgramsProvider.notifier);
    notifier.removeExam(e.id);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text('${e.title} removed'),
        action: SnackBarAction(
          label: 'Undo',
          onPressed: () => notifier.addExam(e.title, e.date, deadline: e.isDeadline),
        ),
      ));
  }

  /// Adds an exam (on [date] if given) or edits [existing].
  Future<void> _edit({ExamEntry? existing, DateTime? date}) async {
    final today = _today;
    final title = TextEditingController(text: existing?.title ?? '');
    var day = existing?.date ?? date ?? today.add(const Duration(days: 7));
    var deadline = existing?.isDeadline ?? false;
    final earliest = today.subtract(const Duration(days: 14));
    final first = day.isBefore(earliest) ? day : earliest;
    final gradient = widget.mode.gradient;
    final accent = widget.mode.colors.first;

    final result = await showNuviaSheet<String>(
      context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SheetHandle(),
              const SizedBox(height: 16),
              Text(existing == null ? 'Add to your schedule' : 'Edit ${existing.isDeadline ? 'deadline' : 'exam'}',
                  style: AppText.display(20)),
              const SizedBox(height: 14),
              SegmentedPill(
                options: const ['Exam', 'Deadline'],
                index: deadline ? 1 : 0,
                onChanged: (i) => setSheet(() => deadline = i == 1),
              ),
              const SizedBox(height: 14),
              NuviaTextField(
                key: const ValueKey('exam-title-field'),
                controller: title,
                label: deadline ? 'What is due?' : 'Subject',
                icon: deadline ? Icons.assignment_rounded : Icons.menu_book_rounded,
                textCapitalization: TextCapitalization.sentences,
              ),
              const SizedBox(height: 12),
              OutlineButtonX(
                label: shortDate(day),
                icon: Icons.calendar_today_rounded,
                color: accent,
                onPressed: () async {
                  final d = await pickDate(ctx,
                      initial: day, first: first, last: today.add(const Duration(days: 365)), accent: accent);
                  if (d != null) setSheet(() => day = dayOnly(d));
                },
              ),
              const SizedBox(height: 18),
              GradientButton(
                key: const ValueKey('exam-save'),
                label: 'Save',
                icon: Icons.check_rounded,
                gradient: gradient,
                onPressed: () => Navigator.pop(ctx, 'save'),
              ),
              if (existing != null) ...[
                const SizedBox(height: 8),
                Center(
                  child: TextButton.icon(
                    key: const ValueKey('exam-delete'),
                    onPressed: () => Navigator.pop(ctx, 'delete'),
                    icon: const Icon(Icons.delete_outline_rounded, size: 18, color: AppColors.coral),
                    label: Text('Remove', style: AppText.body(13, color: AppColors.coral, weight: FontWeight.w700)),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );

    final text = title.text;
    Future<void>.delayed(const Duration(milliseconds: 600), title.dispose); // after the sheet's close animation
    if (!mounted || result == null) return;
    final notifier = ref.read(modeProgramsProvider.notifier);
    if (result == 'delete' && existing != null) {
      _remove(existing);
      return;
    }
    if (existing == null) {
      notifier.addExam(text, day, deadline: deadline);
      showNuviaSnack(context, '${deadline ? 'Deadline' : 'Exam'} added for ${shortDate(day)}');
    } else {
      notifier.updateExam(existing.id, title: text, date: day, deadline: deadline);
      showNuviaSnack(context, 'Saved for ${shortDate(day)}');
    }
    _show(day);
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.day,
    required this.entries,
    required this.isToday,
    required this.isSelected,
    required this.isPast,
    required this.accent,
    required this.onTap,
  });

  final DateTime day;
  final List<ExamEntry> entries;
  final bool isToday, isSelected, isPast;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textColor = isSelected
        ? Colors.white
        : isPast
            ? AppColors.textLow.withValues(alpha: 0.6)
            : AppColors.textHi;
    final label = '${shortDate(day)}${entries.isEmpty ? '' : ', ${entries.length} planned'}';
    return Semantics(
      button: true,
      selected: isSelected,
      label: label,
      excludeSemantics: true,
      child: InkWell(
        key: ValueKey('cal-day-${isoDay(day)}'),
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: SizedBox(
          height: 42,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                width: 28,
                height: 28,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isSelected ? accent : Colors.transparent,
                  border: isToday && !isSelected ? Border.all(color: accent, width: 1.5) : null,
                ),
                child: Text('${day.day}',
                    style: AppText.body(12.5,
                        color: textColor, weight: isToday || isSelected ? FontWeight.w800 : FontWeight.w500)),
              ),
              const SizedBox(height: 3),
              SizedBox(
                height: 5,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (final e in entries.take(3))
                      Container(
                        width: 5,
                        height: 5,
                        margin: const EdgeInsets.symmetric(horizontal: 1),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: e.isDeadline ? ExamCalendarCard.deadlineColor : ExamCalendarCard.examColor,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

const _monthLong = [
  'January', 'February', 'March', 'April', 'May', 'June',
  'July', 'August', 'September', 'October', 'November', 'December'
];
