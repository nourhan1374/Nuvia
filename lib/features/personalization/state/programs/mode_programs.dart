import 'package:material_ui/material_ui.dart';

import 'athlete_program.dart';
import 'baby_program.dart';
import 'couple_program.dart';
import 'elderly_program.dart';
import 'program_json.dart';
import 'shift_program.dart';
import 'student_program.dart';
import 'travel_program.dart';

// ───────────────────────── Everything together ─────────────────────────

@immutable
class ModePrograms {
  const ModePrograms({
    this.exams = const [],
    this.intake = const [],
    this.training = const [],
    this.shifts = const [],
    this.trip,
    this.pastTrips = const [],
    this.couple = const CouplePlan(),
    this.elderly = const ElderlyPlan(),
    this.baby = const BabyPlan(),
    this.dismissedSuggestions = const {},
    this.sleepLabels = const {},
    this.plannedTraining = const {},
  });

  final List<ExamEntry> exams;

  /// Student: daily caffeine and water, one entry per day, newest first.
  final List<IntakeDay> intake;
  final List<TrainingSession> training;
  final List<ShiftEntry> shifts;
  final TripPlan? trip;

  /// Travel: earlier trips, newest first. Their nights stay out of the
  /// baseline too (MR18).
  final List<TripPlan> pastTrips;
  final CouplePlan couple;
  final ElderlyPlan elderly;
  final BabyPlan baby;

  /// Event-based mode suggestions the user closed, by key (e.g. `student:<examId>`),
  /// so the same suggestion is not shown again.
  final Set<String> dismissedSuggestions;

  /// Shift mode: the user's correction of how a sleep was classified, keyed by
  /// [sleepKey] of that session: "night", "day" or "nap".
  final Map<String, String> sleepLabels;

  /// Athlete planner: what the user plans per day ("yyyy-mm-dd" → "rest",
  /// "easy", "moderate" or "hard").
  final Map<String, String> plannedTraining;

  ModePrograms copyWith({
    List<ExamEntry>? exams,
    List<IntakeDay>? intake,
    List<TrainingSession>? training,
    List<ShiftEntry>? shifts,
    TripPlan? trip,
    bool clearTrip = false,
    List<TripPlan>? pastTrips,
    CouplePlan? couple,
    ElderlyPlan? elderly,
    BabyPlan? baby,
    Set<String>? dismissedSuggestions,
    Map<String, String>? sleepLabels,
    Map<String, String>? plannedTraining,
  }) =>
      ModePrograms(
        exams: exams ?? this.exams,
        intake: intake ?? this.intake,
        training: training ?? this.training,
        shifts: shifts ?? this.shifts,
        trip: clearTrip ? null : trip ?? this.trip,
        pastTrips: pastTrips ?? this.pastTrips,
        couple: couple ?? this.couple,
        elderly: elderly ?? this.elderly,
        baby: baby ?? this.baby,
        dismissedSuggestions: dismissedSuggestions ?? this.dismissedSuggestions,
        sleepLabels: sleepLabels ?? this.sleepLabels,
        plannedTraining: plannedTraining ?? this.plannedTraining,
      );

  Map<String, Object?> toJson() => {
        'exams': [for (final e in exams) e.toJson()],
        'intake': [for (final d in intake) d.toJson()],
        'training': [for (final t in training) t.toJson()],
        'shifts': [for (final s in shifts) s.toJson()],
        'trip': trip?.toJson(),
        'pastTrips': [for (final t in pastTrips) t.toJson()],
        'couple': couple.toJson(),
        'elderly': elderly.toJson(),
        'baby': baby.toJson(),
        'dismissed': [...dismissedSuggestions],
        'labels': sleepLabels,
        'planned': plannedTraining,
      };

  static ModePrograms fromJson(Map<String, dynamic> j) {
    Map<String, dynamic> obj(String k) => (j[k] as Map?)?.cast<String, dynamic>() ?? const {};
    final trip = j['trip'];
    return ModePrograms(
      exams: [
        for (final e in jsonList(j['exams']))
          if (ExamEntry.fromJson(e) case final v?) v
      ]..sort((a, b) => a.date.compareTo(b.date)),
      intake: () {
        // One entry per day (the last one saved wins), newest first.
        final byDay = <String, IntakeDay>{
          for (final d in jsonList(j['intake']))
            if (IntakeDay.fromJson(d) case final v?) isoDay(v.date): v
        };
        return byDay.values.toList()..sort((a, b) => b.date.compareTo(a.date));
      }(),
      training: [
        for (final t in jsonList(j['training']))
          if (TrainingSession.fromJson(t) case final v?) v
      ],
      shifts: [
        for (final s in jsonList(j['shifts']))
          if (ShiftEntry.fromJson(s) case final v?) v
      ],
      trip: trip is Map ? TripPlan.fromJson(trip.cast<String, dynamic>()) : null,
      pastTrips: [
        for (final t in jsonList(j['pastTrips']))
          if (TripPlan.fromJson(t) case final v?) v
      ]..sort((a, b) => b.departure.compareTo(a.departure)),
      couple: CouplePlan.fromJson(obj('couple')),
      elderly: ElderlyPlan.fromJson(obj('elderly')),
      baby: BabyPlan.fromJson(obj('baby')),
      dismissedSuggestions: {
        for (final d in (j['dismissed'] as List? ?? const []))
          if (d is String) d
      },
      sleepLabels: {
        for (final e in obj('labels').entries)
          if (e.value is String && const {'night', 'day', 'nap'}.contains(e.value)) e.key: e.value as String,
      },
      plannedTraining: {
        for (final e in obj('planned').entries)
          if (e.value is String && const {'rest', 'easy', 'moderate', 'hard'}.contains(e.value))
            e.key: e.value as String,
      },
    );
  }
}
