import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../export/csv_export.dart';
import '../models/sleep_night.dart';
import 'api_client.dart';
import 'providers.dart';

/// Averages and totals over the nights in a report, all from the recorded
/// sensor data.
class ReportSummary {
  const ReportSummary({
    required this.nights,
    required this.from,
    required this.to,
    required this.avgScore,
    required this.avgSleepMin,
    required this.avgEfficiencyPct,
    required this.avgHeartRate,
    required this.avgBreathing,
    required this.snores,
    required this.coughs,
    required this.bedExits,
  });

  /// [nights] newest first, as the history provider gives them.
  factory ReportSummary.of(List<SleepNight> nights) {
    double avg(num Function(SleepNight) f) =>
        nights.isEmpty ? 0 : nights.fold<double>(0, (a, n) => a + f(n)) / nights.length;
    int sum(int Function(SleepNight) f) => nights.fold<int>(0, (a, n) => a + f(n));
    return ReportSummary(
      nights: nights.length,
      from: nights.isEmpty ? null : nights.last.date,
      to: nights.isEmpty ? null : nights.first.date,
      avgScore: avg((n) => n.score).round(),
      avgSleepMin: avg((n) => n.durationMin).round(),
      avgEfficiencyPct: avg((n) => n.efficiency * 100).round(),
      avgHeartRate: avg((n) => n.hrAvg).round(),
      avgBreathing: (avg((n) => n.respAvg) * 10).round() / 10,
      snores: sum((n) => n.snoreEvents),
      coughs: sum((n) => n.coughEvents),
      bedExits: sum((n) => n.bedExits),
    );
  }

  final int nights;
  final DateTime? from, to; // mornings of the oldest and newest night
  final int avgScore;
  final int avgSleepMin;
  final int avgEfficiencyPct;
  final int avgHeartRate;
  final double avgBreathing;
  final int snores, coughs, bedExits;

  String get sleepLabel => '${avgSleepMin ~/ 60}h ${avgSleepMin % 60}m';

  Map<String, Object?> toJson() => {
        'nights': nights,
        'from': from == null ? null : isoDate(from!),
        'to': to == null ? null : isoDate(to!),
        'avg_score': avgScore,
        'avg_sleep_min': avgSleepMin,
        'avg_efficiency_pct': avgEfficiencyPct,
        'avg_hr_bpm': avgHeartRate,
        'avg_breathing_rpm': avgBreathing,
        'total_snore_events': snores,
        'total_cough_events': coughs,
        'total_bed_exits': bedExits,
      };
}

/// A sleep report a sleeper sent to their doctor from the export sheet.
class SharedReport {
  const SharedReport({
    required this.id,
    required this.patientName,
    required this.patientEmail,
    required this.rangeLabel,
    required this.summary,
    required this.rows,
    required this.sentAt,
    required this.fileName,
    required this.csv,
    this.opened = false,
  });

  final String id;
  final String patientName;
  final String patientEmail;
  final String rangeLabel; // "Last 7 days"
  final ReportSummary summary;
  final List<Map<String, Object?>> rows; // one per night, same columns as the CSV
  final DateTime sentAt;
  final String fileName;
  final String csv;
  final bool opened; // the doctor has looked at it

  SharedReport markOpened() => SharedReport(
        id: id,
        patientName: patientName,
        patientEmail: patientEmail,
        rangeLabel: rangeLabel,
        summary: summary,
        rows: rows,
        sentAt: sentAt,
        fileName: fileName,
        csv: csv,
        opened: true,
      );
}

/// The body of `POST /reports`: who sent it, the range, the summary and
/// every night's values. Built only from the recorded nights.
Map<String, Object?> reportRequestBody({
  required String patientName,
  required String patientEmail,
  required String rangeLabel,
  required List<SleepNight> nights,
}) =>
    {
      'patient': {'name': patientName, 'email': patientEmail},
      'range': rangeLabel,
      'summary': ReportSummary.of(nights).toJson(),
      'nights': sleepNightsJson(nights),
      'csv': sleepNightsCsv(nights),
    };

/// Reports sent to the doctor, newest first.
///
/// With [useMockData] off, [SharedReportsNotifier.send] posts the report to
/// the backend (`POST /reports`) and only lists it once the server accepts
/// it. With mock data on, the list stands in for the backend: a doctor who
/// signs in on this phone during the same run sees the report.
final sharedReportsProvider =
    NotifierProvider<SharedReportsNotifier, List<SharedReport>>(SharedReportsNotifier.new);

class SharedReportsNotifier extends Notifier<List<SharedReport>> {
  @override
  List<SharedReport> build() => const [];

  Future<SharedReport> send({
    required String patientName,
    required String patientEmail,
    required String rangeLabel,
    required List<SleepNight> nights,
    required String fileName,
  }) async {
    final body = reportRequestBody(
      patientName: patientName,
      patientEmail: patientEmail,
      rangeLabel: rangeLabel,
      nights: nights,
    );
    if (useMockData) {
      await Future<void>.delayed(const Duration(milliseconds: 1200)); // network round trip
    } else {
      await ref.read(apiClientProvider).sendReport(body); // throws if the server refuses
    }
    final r = SharedReport(
      id: 'r${DateTime.now().microsecondsSinceEpoch}',
      patientName: patientName,
      patientEmail: patientEmail,
      rangeLabel: rangeLabel,
      summary: ReportSummary.of(nights),
      rows: body['nights']! as List<Map<String, Object?>>,
      sentAt: DateTime.now(),
      fileName: fileName,
      csv: body['csv']! as String,
    );
    state = [r, ...state];
    return r;
  }

  void markOpened(String id) => state = [for (final r in state) r.id == id ? r.markOpened() : r];
}
