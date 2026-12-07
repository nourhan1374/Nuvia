import 'package:material_ui/material_ui.dart';

import 'program_json.dart';

// ───────────────────────── Student (MR04–MR07) ─────────────────────────

/// An exam or deadline the student entered (MR04).
@immutable
class ExamEntry {
  const ExamEntry({required this.id, required this.title, required this.date, this.isDeadline = false});
  final String id;
  final String title;
  final DateTime date;
  final bool isDeadline;

  Map<String, Object?> toJson() => {'id': id, 'title': title, 'date': isoDay(date), 'deadline': isDeadline};
  static ExamEntry? fromJson(Map<String, dynamic> j) {
    final d = parseDate(j['date']);
    if (d == null) return null;
    return ExamEntry(
      id: j['id'] as String? ?? isoDay(d),
      title: j['title'] as String? ?? 'Exam',
      date: d,
      isDeadline: j['deadline'] as bool? ?? false,
    );
  }
}
