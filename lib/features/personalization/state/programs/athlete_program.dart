import 'package:material_ui/material_ui.dart';

import 'program_json.dart';

// ───────────────────────── Athlete (MR08–MR10) ─────────────────────────

enum TrainingIntensity {
  easy('Easy', 1.0),
  moderate('Moderate', 1.5),
  hard('Hard', 2.0);

  const TrainingIntensity(this.label, this.factor);
  final String label;

  /// Load multiplier: load = minutes × factor.
  final double factor;
}

/// A logged training session (MR08).
@immutable
class TrainingSession {
  const TrainingSession({
    required this.id,
    required this.date,
    required this.type,
    required this.durationMin,
    required this.intensity,
    this.demo = false,
  });
  final String id;
  final DateTime date;
  final String type;
  final int durationMin;
  final TrainingIntensity intensity;

  /// A sample session added with "Add a sample week" (DEMO ONLY), shown with a
  /// label and removable in one tap, so it is never mistaken for real training.
  final bool demo;

  TrainingSession copyWith({DateTime? date, String? type, int? durationMin, TrainingIntensity? intensity}) =>
      TrainingSession(
        id: id,
        date: date ?? this.date,
        type: type ?? this.type,
        durationMin: durationMin ?? this.durationMin,
        intensity: intensity ?? this.intensity,
        demo: demo,
      );

  double get load => durationMin * intensity.factor;

  static const types = ['Running', 'Gym', 'Football', 'Swimming', 'Cycling', 'Other'];

  Map<String, Object?> toJson() => {
        'id': id,
        'date': isoDay(date),
        'type': type,
        'durationMin': durationMin,
        'intensity': intensity.name,
        if (demo) 'demo': true,
      };
  static TrainingSession? fromJson(Map<String, dynamic> j) {
    final d = parseDate(j['date']);
    final m = j['durationMin'];
    if (d == null || m is! num) return null;
    return TrainingSession(
      id: j['id'] as String? ?? '${isoDay(d)}_$m',
      date: d,
      type: j['type'] as String? ?? 'Other',
      durationMin: m.toInt(),
      intensity: TrainingIntensity.values
          .firstWhere((i) => i.name == j['intensity'], orElse: () => TrainingIntensity.moderate),
      demo: j['demo'] == true,
    );
  }
}
