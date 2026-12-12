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

  ExamEntry copyWith({String? title, DateTime? date, bool? isDeadline}) => ExamEntry(
        id: id,
        title: title ?? this.title,
        date: date ?? this.date,
        isDeadline: isDeadline ?? this.isDeadline,
      );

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

/// One day of the student's caffeine and water log. Entered by the user in
/// Student mode (not demo data) and saved per account with the other programs.
@immutable
class IntakeDay {
  const IntakeDay({required this.date, this.caffeineCups = 0, this.waterGlasses = 0});
  final DateTime date;

  /// Coffee, tea, energy drinks or cola, one cup or can each.
  final int caffeineCups;

  /// Glasses of water (about 250 ml each).
  final int waterGlasses;

  static const maxPerDay = 30;

  /// Glasses a day shown as the water target.
  static const waterTarget = 8;

  /// From this many cups the day is highlighted.
  static const highCaffeine = 3;

  IntakeDay copyWith({int? caffeineCups, int? waterGlasses}) => IntakeDay(
        date: date,
        caffeineCups: (caffeineCups ?? this.caffeineCups).clamp(0, maxPerDay).toInt(),
        waterGlasses: (waterGlasses ?? this.waterGlasses).clamp(0, maxPerDay).toInt(),
      );

  bool get isEmpty => caffeineCups == 0 && waterGlasses == 0;

  Map<String, Object?> toJson() => {'date': isoDay(date), 'caffeine': caffeineCups, 'water': waterGlasses};
  static IntakeDay? fromJson(Map<String, dynamic> j) {
    final d = parseDate(j['date']);
    if (d == null) return null;
    int count(Object? v) => v is num ? v.toInt().clamp(0, maxPerDay).toInt() : 0;
    return IntakeDay(date: dayOnly(d), caffeineCups: count(j['caffeine']), waterGlasses: count(j['water']));
  }
}
