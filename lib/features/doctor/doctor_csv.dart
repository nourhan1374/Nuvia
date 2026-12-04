import '../../core/export/csv_export.dart';
import 'doctor_data.dart';

/// One row per recorded night for a patient, newest first. Empty (header
/// only) when the patient hasn't agreed to share their data.
String patientNightsCsv(DoctorPatient p) => toCsv(
      const [
        'patient', 'mrn', 'date', 'score', 'bedtime', 'wake_time', 'asleep_h', 'time_in_bed_min', 'latency_min',
        'efficiency_pct', 'deep_pct', 'rem_pct', 'light_pct', 'awake_pct', 'awakenings', 'bed_exits',
        'hr_avg_bpm', 'hr_min_bpm', 'hr_max_bpm', 'breathing_rpm', 'rdi_per_h', 'movement_index',
        'snore_min', 'cough_events', 'room_temp_c', 'humidity_pct', 'eco2_ppm', 'guardian_note',
      ],
      (p.consented ? p.nights : const <PatientNight>[]).map((n) => [
            p.name, p.mrn, n.date, n.score, n.bedtime, n.wake, n.hours, n.inBedMin, n.latencyMin,
            n.efficiency, n.deepPct, n.remPct, n.lightPct, n.awakePct, n.awakenings, n.bedExits,
            n.heartRate, n.hrMin, n.hrMax, n.respiration, n.rdi, n.movement,
            n.snoreMin, n.coughEvents, n.roomTemp, n.humidity, n.co2, n.note,
          ]),
    );
