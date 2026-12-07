import 'package:material_ui/material_ui.dart';

import 'program_json.dart';

// ───────────────────────── Shift Worker (MR11–MR14) ─────────────────────────

/// The shift worked on a given day (MR11). A rota with more than one kind of
/// working shift is a rotating schedule.
enum ShiftType {
  day('Day', TimeOfDay(hour: 7, minute: 0), TimeOfDay(hour: 15, minute: 0), Icons.wb_sunny_rounded),
  evening('Evening', TimeOfDay(hour: 15, minute: 0), TimeOfDay(hour: 23, minute: 0), Icons.wb_twilight_rounded),
  night('Night', TimeOfDay(hour: 23, minute: 0), TimeOfDay(hour: 7, minute: 0), Icons.nightlight_round),
  off('Off', TimeOfDay(hour: 0, minute: 0), TimeOfDay(hour: 0, minute: 0), Icons.weekend_rounded);

  const ShiftType(this.label, this.start, this.end, this.icon);
  final String label;
  final TimeOfDay start;
  final TimeOfDay end;
  final IconData icon;

  bool get isWork => this != off;
}

@immutable
class ShiftEntry {
  const ShiftEntry(this.date, this.type);
  final DateTime date;
  final ShiftType type;

  Map<String, Object?> toJson() => {'date': isoDay(date), 'type': type.name};
  static ShiftEntry? fromJson(Map<String, dynamic> j) {
    final d = parseDate(j['date']);
    final t = ShiftType.values.where((s) => s.name == j['type']);
    return d == null || t.isEmpty ? null : ShiftEntry(d, t.first);
  }
}
