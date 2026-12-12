import 'package:flutter_test/flutter_test.dart';
import 'package:nuvia/core/api/mock_repository.dart';
import 'package:nuvia/core/models/guardian.dart';
import 'package:nuvia/core/models/sleep_night.dart';
import 'package:nuvia/features/sleep_analytics/data/night_analytics.dart';

/// A small hand-made night: [bed] is the bedtime, [awake] minutes awake in total.
SleepNight _night(DateTime bed, {int inBed = 480, int score = 80, double latency = 10, double temp = 20, double hum = 50}) {
  final morning = DateTime(bed.year, bed.month, bed.day).add(Duration(days: bed.hour >= 12 ? 1 : 0));
  final points = inBed ~/ 10;
  List<double> flat(double v) => List.filled(points, v);
  return SleepNight(
    date: morning,
    score: score,
    timeInBedMin: inBed,
    bedtime: bed,
    stages: [
      StageSegment(SleepStage.awake, 0, latency),
      StageSegment(SleepStage.light, latency, 200),
      StageSegment(SleepStage.deep, latency + 200, 100),
      StageSegment(SleepStage.rem, latency + 300, inBed - latency - 300),
    ],
    heartRate: flat(60),
    respiration: flat(15),
    movement: flat(0.1),
    soundDb: flat(33),
    temperature: flat(temp),
    humidity: flat(hum),
    tvoc: flat(120),
    eco2: flat(600),
    snoreEvents: 5,
    coughEvents: 0,
    bedExits: 0,
    avgLoadKg: 55,
  );
}

void main() {
  group('clock helpers', () {
    test('evening axis keeps times either side of midnight in order', () {
      expect(eveningOf(23, 50), 710);
      expect(eveningOf(0, 20), 740);
      expect(eveningOf(0, 20) - eveningOf(23, 50), 30);
      expect(clockFromEvening(740), '00:20');
      expect(clockFromEvening(710), '23:50');
      expect(clockFromEvening(710 + 1440), '23:50');
    });

    test('hours and minutes', () {
      expect(hoursMinutes(437), '7h 17m');
      expect(hoursMinutes(45), '45m');
      expect(hoursMinutes(-90), '1h 30m');
    });
  });

  group('personal baseline', () {
    final nights = MockRepository.nights(35);

    test('learns only from nights before the one shown', () {
      final b = baselineFor(nights, 0);
      expect(b.ready, isTrue);
      expect(b.nightsUsed, kBaselineWindow);
      final scores = [for (final n in nights.skip(1).take(kBaselineWindow)) n.score.toDouble()];
      expect(b.row('score')!.range.median, medianOf(scores));
      expect(b.row('score')!.value, nights.first.score);
    });

    test('is not ready with fewer than 7 earlier nights', () {
      final b = baselineFor(nights, 30); // 4 nights before it
      expect(b.ready, isFalse);
      expect(b.nightsToGo, 3);
      expect(b.rows, isEmpty);
      expect(baselineFor(nights, 34).nightsUsed, 0);
      expect(baselineFor(const [], 0).rows, isEmpty);
    });

    test('usual range has a minimum width and flags values outside it', () {
      final r = UsualRange.of([10, 10, 10, 10, 10], minSpread: 2);
      expect(r.spread, 2);
      expect(r.trendOf(12), Trend.typical);
      expect(r.trendOf(14), Trend.higher);
      expect(r.trendOf(6), Trend.lower);
    });

    test('usual range never goes below zero (no "usual -4–37" snores)', () {
      final r = UsualRange.of([2, 30, 5, 25, 3, 28, 4], minSpread: 3);
      expect(r.median - kUsualWidth * r.spread, lessThan(0));
      expect(r.low, 0);
      for (var i = 0; i < nights.length; i++) {
        for (final row in baselineFor(nights, i).rows) {
          expect(row.range.low, greaterThanOrEqualTo(0), reason: '${row.metric.id} on night $i');
        }
      }
    });

    test('a later bedtime across midnight counts as later, not earlier', () {
      final history = [
        _night(DateTime(2026, 12, 8, 1, 30)), // tonight: 01:30
        for (var i = 1; i <= 10; i++) _night(DateTime(2026, 12, 7 - i, 23, 0)),
      ];
      final bed = baselineFor(history, 0).row('bedtime')!;
      expect(bed.trend, Trend.higher);
      expect(bed.trendLabel, 'Later than usual');
      expect(bed.isGood, isNull); // bedtime is neither good nor bad on its own
    });

    test('lower-is-better readings above usual are marked worse', () {
      final m = kBaselineMetrics.firstWhere((m) => m.id == 'resting_hr');
      final c = MetricComparison(m, 70, const UsualRange(60, 2));
      expect(c.trend, Trend.higher);
      expect(c.isGood, isFalse);
    });
  });

  group('what may have shaped a night', () {
    test('worst first, and the goal and plan are used', () {
      final n = _night(DateTime(2026, 12, 7, 23, 0), inBed: 420, latency: 45, temp: 25.5);
      final f = nightFactors(n, goalHours: 8, plannedBed: eveningOf(23, 0));
      expect(f.map((x) => x.level.index), orderedEquals([...f.map((x) => x.level.index)]..sort()));
      expect(f.firstWhere((x) => x.id == 'latency').level, FactorLevel.poor);
      expect(f.firstWhere((x) => x.id == 'temperature').level, FactorLevel.poor);
      expect(f.firstWhere((x) => x.id == 'bedtime').level, FactorLevel.good);
      expect(f.firstWhere((x) => x.id == 'duration').note, contains('short of your 8h goal'));
      expect(f.any((x) => x.logged), isFalse);
    });

    test('journal habits are added and marked as logged', () {
      final n = _night(DateTime(2026, 12, 7, 23, 0));
      final j = JournalEntry(date: DateTime(2026, 12, 7, 18), caffeineCups: 4, exerciseMin: 30, stress: 2, screenMin: 20);
      expect(journalFor(n, [j]), same(j));
      expect(journalFor(n, [JournalEntry(date: DateTime(2026, 12, 5), caffeineCups: 0, exerciseMin: 0, stress: 1, screenMin: 0)]), isNull);
      final f = nightFactors(n, goalHours: 7, journal: j);
      expect(f.where((x) => x.logged).length, 4);
      expect(f.firstWhere((x) => x.id == 'caffeine').level, FactorLevel.poor);
      expect(f.firstWhere((x) => x.id == 'exercise').level, FactorLevel.good);
    });
  });

  group('week / month summary', () {
    test('bedtimes either side of midnight average correctly', () {
      final nights = [
        _night(DateTime(2026, 12, 7, 23, 40), inBed: 420),
        _night(DateTime(2026, 12, 7, 0, 20), inBed: 420),
      ];
      final s = PeriodSummary.of(nights, goalHours: 8);
      expect(clockFromEvening(s.avgBed), '00:00');
      expect(s.bedSpread, closeTo(20, 0.001));
      expect(s.rhythmLabel, 'Steady rhythm');
    });

    test('sleep debt is never negative and goal nights are counted', () {
      final long = [for (var i = 0; i < 3; i++) _night(DateTime(2026, 12, 7 - i, 22, 0), inBed: 600)];
      final s = PeriodSummary.of(long, goalHours: 8);
      expect(s.sleepDebtMin, 0);
      expect(s.goalNights, 3);
      final short = PeriodSummary.of([_night(DateTime(2026, 12, 7, 23, 0), inBed: 370, latency: 10)], goalHours: 8);
      expect(short.sleepDebtMin, 120); // 480 goal − 360 asleep
      expect(PeriodSummary.of(const [], goalHours: 8).nights, 0);
    });

    test('stage shares add up to one', () {
      final share = stageShare(MockRepository.nights(7));
      expect(share.values.fold(0.0, (a, b) => a + b), closeTo(1, 1e-9));
      expect(stageShare(const []).values.every((v) => v == 0), isTrue);
    });
  });

  test('alerts are matched to the night they happened in', () {
    final nights = MockRepository.nights(3);
    final alerts = MockRepository.alerts();
    final last = alertsDuring(nights[0], alerts).map((a) => a.id);
    final before = alertsDuring(nights[1], alerts).map((a) => a.id);
    expect(last, containsAll(['a1', 'a2']));
    expect(last, isNot(contains('a3')));
    expect(before, contains('a3'));
    // Oldest first.
    final times = alertsDuring(nights[0], alerts).map((a) => a.time).toList();
    expect(times, orderedEquals([...times]..sort()));
  });
}
