import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'doctor_data.dart';

/// Ids of alerts the doctor has marked as reviewed.
final reviewedAlertsProvider = StateProvider<Set<String>>((ref) => <String>{});

/// Patients the doctor pinned for quick access.
final pinnedPatientsProvider = StateProvider<Set<String>>((ref) => <String>{'omar'});

/// Follow-up visits booked from the app (override the demo data).
final visitOverridesProvider = StateProvider<Map<String, DateTime>>((ref) => <String, DateTime>{});

/// Custom alert thresholds per patient (missing = standard thresholds).
final thresholdsProvider = StateProvider<Map<String, AlertThresholds>>((ref) => <String, AlertThresholds>{});

/// Thresholds in force for one patient. Call from build methods.
AlertThresholds thresholdsOf(WidgetRef ref, String patientId) =>
    ref.watch(thresholdsProvider)[patientId] ?? const AlertThresholds();

/// Every current alert (reviewed or not) using each patient's thresholds.
final allAlertsProvider = Provider<List<DoctorAlert>>((ref) {
  final th = ref.watch(thresholdsProvider);
  return [
    for (final p in DoctorData.patients) ...p.alertsWith(th[p.id] ?? const AlertThresholds()),
  ];
});

/// All alerts still waiting for review, most severe and newest first.
final openAlertsProvider = Provider<List<DoctorAlert>>((ref) {
  final reviewed = ref.watch(reviewedAlertsProvider);
  final list = <DoctorAlert>[
    for (final a in ref.watch(allAlertsProvider))
      if (!reviewed.contains(a.id)) a,
  ];
  list.sort((a, b) {
    final byLevel = a.level.index.compareTo(b.level.index);
    return byLevel != 0 ? byLevel : b.date.compareTo(a.date);
  });
  return list;
});

/// Next visit for a patient, taking bookings made in the app into account.
DateTime? nextVisitOf(WidgetRef ref, DoctorPatient p) => ref.watch(visitOverridesProvider)[p.id] ?? p.nextVisit;

final clinicalNotesProvider =
    NotifierProvider<ClinicalNotesNotifier, Map<String, List<ClinicalNote>>>(ClinicalNotesNotifier.new);

class ClinicalNotesNotifier extends Notifier<Map<String, List<ClinicalNote>>> {
  @override
  Map<String, List<ClinicalNote>> build() => {
        for (final e in DoctorData.seedNotes.entries) e.key: List<ClinicalNote>.of(e.value),
      };

  void add(String patientId, ClinicalNote note) {
    state = {
      ...state,
      patientId: [note, ...(state[patientId] ?? const <ClinicalNote>[])],
    };
  }
}

final carePlanProvider = NotifierProvider<CarePlanNotifier, Map<String, List<CareTask>>>(CarePlanNotifier.new);

class CarePlanNotifier extends Notifier<Map<String, List<CareTask>>> {
  @override
  Map<String, List<CareTask>> build() => {
        for (final e in DoctorData.seedPlans.entries) e.key: List<CareTask>.of(e.value),
      };

  void toggle(String patientId, int index) {
    final list = List<CareTask>.of(state[patientId] ?? const <CareTask>[]);
    if (index < 0 || index >= list.length) return;
    list[index] = list[index].toggled();
    state = {...state, patientId: list};
  }

  void add(String patientId, String title) {
    state = {
      ...state,
      patientId: [...(state[patientId] ?? const <CareTask>[]), CareTask(title)],
    };
  }
}
