import 'package:flutter_test/flutter_test.dart';
import 'package:nuvia/core/api/mock_repository.dart';
import 'package:nuvia/core/models/sleep_night.dart';
import 'package:nuvia/features/live_monitoring/logic/live_alerts.dart';
import 'package:nuvia/features/live_monitoring/logic/night_summary.dart';

/// A copy of [n] with some readings replaced.
SleepNight _with(
  SleepNight n, {
  double? temp,
  double? humidity,
  double? eco2,
  int? snores,
  int? coughs,
  int? exits,
  double? hr,
  double? rr,
}) =>
    SleepNight(
      date: n.date,
      score: n.score,
      timeInBedMin: n.timeInBedMin,
      bedtime: n.bedtime,
      stages: n.stages,
      heartRate: hr == null ? n.heartRate : List.filled(n.heartRate.length, hr),
      respiration: rr == null ? n.respiration : List.filled(n.respiration.length, rr),
      movement: n.movement,
      soundDb: n.soundDb,
      temperature: temp == null ? n.temperature : List.filled(n.temperature.length, temp),
      humidity: humidity == null ? n.humidity : List.filled(n.humidity.length, humidity),
      tvoc: n.tvoc,
      eco2: eco2 == null ? n.eco2 : List.filled(n.eco2.length, eco2),
      snoreEvents: snores ?? n.snoreEvents,
      coughEvents: coughs ?? n.coughEvents,
      bedExits: exits ?? n.bedExits,
      avgLoadKg: n.avgLoadKg,
    );

void main() {
  final nights = MockRepository.nights(15);
  final history = nights.skip(1).toList();
  const ranges = NormalRanges(); // dataset ranges: heart 45–85, breathing 10–20, 18–25 °C, 35–60 %
  final calm = _with(nights.first, temp: 21, humidity: 50, eco2: 700, snores: 5, coughs: 0, exits: 0, hr: 60, rr: 15);

  SummaryItem item(NightSummary s, SummaryTopic t) => s.items.firstWhere((i) => i.topic == t);

  test('a calm night: everything in range, plain sentence', () {
    final s = NightSummary.from(calm, ranges, history: history);
    for (final t in [SummaryTopic.heart, SummaryTopic.breathing, SummaryTopic.snoring, SummaryTopic.cough, SummaryTopic.bed, SummaryTopic.room, SummaryTopic.air]) {
      expect(item(s, t).ok, isTrue, reason: '$t');
    }
    expect(s.outOfRange, 0);
    expect(s.text, contains('Heart rate and breathing stayed in your normal range.'));
    expect(s.text, contains('The room was comfortable.'));
    expect(s.text, contains('snored 5 times'));
  });

  test('readings outside the range are flagged and counted', () {
    final s = NightSummary.from(_with(calm, hr: 95, temp: 27, eco2: 1300), ranges, history: history);
    expect(item(s, SummaryTopic.heart).ok, isFalse);
    expect(item(s, SummaryTopic.room).ok, isFalse);
    expect(item(s, SummaryTopic.room).note, contains('warmer'));
    expect(item(s, SummaryTopic.air).ok, isFalse);
    expect(s.outOfRange, greaterThanOrEqualTo(calm.heartRate.length * 2));
    expect(s.text, startsWith('You slept'));
    expect(s.text, contains('Heart rate left your normal range'));
  });

  test('coughs, getting up and snoring more than usual are flagged', () {
    final s = NightSummary.from(_with(calm, coughs: 5, exits: 3, snores: 80), ranges, history: history);
    expect(item(s, SummaryTopic.cough).ok, isFalse);
    expect(item(s, SummaryTopic.bed).ok, isFalse);
    expect(item(s, SummaryTopic.snoring).ok, isFalse);
    expect(s.text, contains('coughed 5 times'));
    expect(s.text, contains('got up 3 times'));
    expect(s.needsLook, greaterThanOrEqualTo(3));
  });

  test('works on the real mock night with learned ranges', () {
    final s = NightSummary.from(nights.first, NormalRanges.fromNights(nights), history: history);
    expect(s.items, hasLength(8));
    expect(s.text, isNotEmpty);
  });
}
