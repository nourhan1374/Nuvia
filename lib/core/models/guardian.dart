import 'package:material_ui/material_ui.dart';

enum AlertType { respiratory, asthma, nightmare, activity }

enum AlertSeverity { info, notice, attention }

extension AlertTypeX on AlertType {
  String get label => switch (this) {
        AlertType.respiratory => 'Breathing pattern',
        AlertType.asthma => 'Asthma Sleep Guardian',
        AlertType.nightmare => 'Nightmare Guardian',
        AlertType.activity => 'Night activity',
      };

  IconData get icon => switch (this) {
        AlertType.respiratory => Icons.air_rounded,
        AlertType.asthma => Icons.health_and_safety_rounded,
        AlertType.nightmare => Icons.psychology_rounded,
        AlertType.activity => Icons.directions_walk_rounded,
      };
}

class Evidence {
  const Evidence(this.label, this.value, this.detail, {this.sensor = ''});
  final String label;
  final String value;
  final String detail;
  final String sensor; // ADXL355 · FSR · INMP441 · SHT31 · SGP30
}

class GuardianAlert {
  const GuardianAlert({
    required this.id,
    required this.type,
    required this.severity,
    required this.title,
    required this.summary,
    required this.time,
    required this.evidence,
    required this.series,
    required this.seriesUnit,
    required this.highlightStart,
    required this.highlightEnd,
    required this.baselineLow,
    required this.baselineHigh,
    this.reviewed = false,
  });

  final String id;
  final AlertType type;
  final AlertSeverity severity;
  final String title;
  final String summary;
  final DateTime time;
  final List<Evidence> evidence;
  final List<double> series; // one value per minute around the event
  final String seriesUnit;
  final int highlightStart;
  final int highlightEnd;
  final double baselineLow;
  final double baselineHigh;
  final bool reviewed;

  GuardianAlert copyWith({bool? reviewed}) => GuardianAlert(
        id: id,
        type: type,
        severity: severity,
        title: title,
        summary: summary,
        time: time,
        evidence: evidence,
        series: series,
        seriesUnit: seriesUnit,
        highlightStart: highlightStart,
        highlightEnd: highlightEnd,
        baselineLow: baselineLow,
        baselineHigh: baselineHigh,
        reviewed: reviewed ?? this.reviewed,
      );
}

class Insight {
  const Insight({
    required this.title,
    required this.body,
    required this.icon,
    required this.color,
    required this.tag,
  });
  final String title;
  final String body;
  final IconData icon;
  final Color color;
  final String tag;
}

class JournalEntry {
  const JournalEntry({
    required this.date,
    required this.caffeineCups,
    required this.exerciseMin,
    required this.stress,
    required this.screenMin,
    this.note = '',
  });
  final DateTime date;
  final int caffeineCups;
  final int exerciseMin;
  final int stress; // 1..5
  final int screenMin;
  final String note;
}

class PlanStep {
  const PlanStep(this.title, this.subtitle, {this.done = false});
  final String title;
  final String subtitle;
  final bool done;
  PlanStep toggled() => PlanStep(title, subtitle, done: !done);
}
