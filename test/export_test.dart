import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nuvia/core/api/mock_repository.dart';
import 'package:nuvia/core/api/shared_reports.dart';
import 'package:nuvia/core/export/csv_export.dart';
import 'package:nuvia/core/export/sleep_csv.dart';
import 'package:nuvia/features/doctor/doctor_csv.dart';
import 'package:nuvia/features/doctor/doctor_data.dart';

void main() {
  group('CSV export', () {
    test('quotes commas, quotes and line breaks; CRLF between rows', () {
      final csv = toCsv(['a', 'b'], [
        ['x,y', 'say "hi"'],
        ['line\nbreak', null],
        [2.0, 2.25],
      ]);
      expect(csv, 'a,b\r\n"x,y","say ""hi"""\r\n"line\nbreak",\r\n2,2.25');
    });

    test('one row per night with every column filled', () {
      final nights = MockRepository.nights(7);
      final lines = sleepNightsCsv(nights).split('\r\n');
      expect(lines.length, 8);
      final cols = lines.first.split(',').length;
      for (final l in lines.skip(1)) {
        expect(l.split(',').length, cols);
        expect(l.split(','), isNot(contains('')));
      }
      expect(lines[1], matches(RegExp(r'^\d{4}-\d{2}-\d{2},')));
    });

    test('patient CSV respects consent', () {
      final shared = DoctorData.patients.firstWhere((p) => p.consented);
      final pending = DoctorData.patients.firstWhere((p) => !p.consented);
      expect(patientNightsCsv(shared).split('\r\n').length, shared.nights.length + 1);
      expect(patientNightsCsv(pending).split('\r\n').length, 1);
    });

    test('every-10-minutes CSV has one row per reading', () {
      final nights = MockRepository.nights(2);
      final lines = SleepCsv.raw(nights).trim().split('\n');
      expect(lines.length, 1 + nights.fold<int>(0, (a, n) => a + n.heartRate.length));
      expect(SleepCsv.summary(nights), sleepNightsCsv(nights));
    });

    test('file name has a date and .csv', () {
      expect(csvFileName('sleep-7-days'), matches(RegExp(r'^nuvia-sleep-7-days-\d{4}-\d{2}-\d{2}\.csv$')));
    });
  });

  test('the report request carries the real nights and matching averages', () {
    final nights = MockRepository.nights(7);
    final body = reportRequestBody(patientName: 'Mona', patientEmail: 'm@x.io', rangeLabel: 'Last 7 days', nights: nights);
    final rows = body['nights']! as List<Map<String, Object?>>;
    final summary = body['summary']! as Map<String, Object?>;
    expect(rows.length, 7);
    expect(rows.first['date'], isoDate(nights.first.date));
    expect(rows.map((r) => r['score']), nights.map((n) => n.score));
    final avg = nights.fold<int>(0, (a, n) => a + n.score) / 7;
    expect(summary['avg_score'], avg.round());
    expect(summary['total_snore_events'], nights.fold<int>(0, (a, n) => a + n.snoreEvents));
    expect(summary['from'], isoDate(nights.last.date));
    expect(summary['to'], isoDate(nights.first.date));
    // The CSV and the JSON rows come from the same columns.
    final csvLines = (body['csv']! as String).split('\r\n');
    expect(csvLines.first.split(','), rows.first.keys.toList());
    expect(csvLines[1].split(',')[1], '${rows.first['score']}');
  });

  test('sent reports reach the doctor inbox, newest first', () async {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    final nights = MockRepository.nights(7);
    Future<void> send(String who) => c.read(sharedReportsProvider.notifier).send(
          patientName: who, patientEmail: '$who@x.io', rangeLabel: 'Last 7 days', nights: nights, fileName: 'f.csv');
    await send('A');
    await send('B');
    final list = c.read(sharedReportsProvider);
    expect(list.map((r) => r.patientName), ['B', 'A']);
    expect(list.first.summary.nights, 7);
    expect(list.first.rows.length, 7);
    expect(list.every((r) => !r.opened), isTrue);
    c.read(sharedReportsProvider.notifier).markOpened(list.last.id);
    expect(c.read(sharedReportsProvider).last.opened, isTrue);
  });
}
