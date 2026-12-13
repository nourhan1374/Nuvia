import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nuvia/core/api/mock_repository.dart';
import 'package:nuvia/core/api/mock_sensor_service.dart';
import 'package:nuvia/core/api/providers.dart';
import 'package:nuvia/core/models/sensor_packet.dart';
import 'package:nuvia/features/live_monitoring/logic/live_alerts.dart';
import 'package:nuvia/features/live_monitoring/state/live_alerts_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _t0 = DateTime(2026, 12, 8, 2, 0);

SensorPacket _p(
  int second, {
  double hr = 62,
  double rr = 15,
  double movement = 0.05,
  bool occupied = true,
  double temp = 22,
  double rh = 48,
  int eco2 = 600,
}) =>
    SensorPacket(
      time: _t0.add(Duration(seconds: second)),
      heartRate: hr,
      respiration: rr,
      movement: movement,
      accelRms: 4,
      fsrKg: occupied ? const [14, 16, 11, 12] : const [0, 0, 0, 0],
      occupied: occupied,
      bedExits: 0,
      soundDb: 33,
      snoringNow: false,
      snoreCount: 0,
      coughCount: 0,
      temperature: temp,
      humidity: rh,
      tvoc: 120,
      eco2: eco2,
      rssi: -55,
    );

/// Feeds seconds [from]..[to) built by [make] and returns every alert raised.
List<LiveAlert> _run(LiveAlertEngine e, int from, int to, SensorPacket Function(int s) make) =>
    [for (var s = from; s < to; s++) ...e.check(make(s))];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized(); // alerts trigger haptics

  group('LiveAlertEngine', () {
    test('normal readings raise nothing', () {
      expect(_run(LiveAlertEngine(), 0, 600, _p), isEmpty);
    });

    test('high heart rate alerts only after it stays high for 15 s', () {
      final e = LiveAlertEngine();
      expect(_run(e, 0, 15, (s) => _p(s, hr: 110)), isEmpty);
      final a = e.check(_p(15, hr: 110));
      expect(a.single.kind, LiveAlertKind.heartHigh);
      expect(a.single.level, LiveAlertLevel.warning);
    });

    test('one noisy second resets the hold', () {
      final e = LiveAlertEngine();
      final alerts = _run(e, 0, 30, (s) => _p(s, hr: s == 10 ? 62 : 110));
      // High from 0–9, normal at 10, high again from 11: fires at 26, not 15.
      expect(alerts.single.time, _t0.add(const Duration(seconds: 26)));
    });

    test('the same alert does not repeat within the cooldown', () {
      final e = LiveAlertEngine();
      final alerts = _run(e, 0, 9 * 60, (s) => _p(s, hr: 110));
      expect(alerts.length, 1);
      final later = _run(e, 9 * 60, 11 * 60, (s) => _p(s, hr: 110));
      expect(later.length, 1, reason: 'fires again once 10 minutes have passed');
    });

    test('heart rate is ignored while moving or out of bed', () {
      final e = LiveAlertEngine();
      expect(_run(e, 0, 60, (s) => _p(s, hr: 120, movement: 0.8)), isEmpty);
      expect(_run(e, 60, 120, (s) => _p(s, hr: 120, occupied: false)).where((a) => a.kind == LiveAlertKind.heartHigh),
          isEmpty);
    });

    test('a breathing pause is urgent and fires after 10 s', () {
      final e = LiveAlertEngine();
      final alerts = _run(e, 0, 11, (s) => _p(s, rr: 1));
      expect(alerts.single.kind, LiveAlertKind.breathingPause);
      expect(alerts.single.level, LiveAlertLevel.urgent);
    });

    test('slow breathing that is not a pause raises breathingLow', () {
      final alerts = _run(LiveAlertEngine(), 0, 20, (s) => _p(s, rr: 6));
      expect(alerts.single.kind, LiveAlertKind.breathingLow);
    });

    test('leaving the bed alerts at once, and again after 20 minutes away', () {
      final e = LiveAlertEngine();
      e.check(_p(0));
      final exit = e.check(_p(1, occupied: false));
      expect(exit.single.kind, LiveAlertKind.bedExit);
      final away = _run(e, 2, 21 * 60 + 2, (s) => _p(s, occupied: false));
      expect(away.single.kind, LiveAlertKind.outOfBedLong);
    });

    test('returning to bed stops the out-of-bed timer', () {
      final e = LiveAlertEngine();
      e.check(_p(0));
      e.check(_p(1, occupied: false));
      e.check(_p(60));
      final alerts = _run(e, 61, 61 + 19 * 60, (s) => _p(s, occupied: false));
      expect(alerts.where((a) => a.kind == LiveAlertKind.outOfBedLong), isEmpty);
    });

    test('room alerts wait a full minute', () {
      final e = LiveAlertEngine();
      expect(_run(e, 0, 60, (s) => _p(s, eco2: 1400, temp: 28, rh: 75)), isEmpty);
      final kinds = e.check(_p(60, eco2: 1400, temp: 28, rh: 75)).map((a) => a.kind).toSet();
      expect(kinds, {LiveAlertKind.airStuffy, LiveAlertKind.roomWarm, LiveAlertKind.humidity});
    });

    test('uses the person\'s own range when it has one', () {
      const personal = NormalRanges(heart: MetricRange(50, 70, mean: 60, source: RangeSource.personal, nights: 14));
      final alerts = _run(LiveAlertEngine(personal), 0, 20, (s) => _p(s, hr: 75));
      expect(alerts.single.kind, LiveAlertKind.heartHigh);
      expect(alerts.single.message, contains('your usual 50–70'));
      // 75 bpm is inside the dataset range, so no alert without a personal one.
      expect(_run(LiveAlertEngine(), 0, 20, (s) => _p(s, hr: 75)), isEmpty);
    });

    test('lost signal alerts after 10 s without packets', () {
      final e = LiveAlertEngine();
      expect(e.checkSignal(_t0.add(const Duration(seconds: 9)), _t0), isNull);
      expect(e.checkSignal(_t0.add(const Duration(seconds: 10)), _t0)?.kind, LiveAlertKind.signalLost);
      expect(e.checkSignal(_t0, null), isNull);
    });

    test('reset forgets cooldowns', () {
      final e = LiveAlertEngine();
      expect(_run(e, 0, 11, (s) => _p(s, rr: 1)), hasLength(1));
      e.reset();
      expect(_run(e, 11, 22, (s) => _p(s, rr: 1)), hasLength(1));
    });
  });

  group('NormalRanges', () {
    test('falls back to the dataset average with fewer than 3 nights', () {
      final r = NormalRanges.learn([[60, 62], [61]], DatasetNorms.heart, minHalfWidth: 8, floor: 35, ceiling: 120);
      expect(r.source, RangeSource.dataset);
      expect(r.low, DatasetNorms.heart.low);
    });

    test('learns mean ± 2.5 standard deviations from the person\'s nights', () {
      final nights = [for (var i = 0; i < 5; i++) [50.0, 70.0]]; // mean 60, sd 10
      final r = NormalRanges.learn(nights, DatasetNorms.heart, minHalfWidth: 8, floor: 35, ceiling: 120);
      expect(r.source, RangeSource.personal);
      expect(r.nights, 5);
      expect(r.mean, closeTo(60, 1e-9));
      expect(r.low, closeTo(35, 1e-9));
      expect(r.high, closeTo(85, 1e-9));
    });

    test('never narrower than the minimum width, never past safe limits', () {
      final flat = [for (var i = 0; i < 5; i++) [60.0, 60.0]];
      final r = NormalRanges.learn(flat, DatasetNorms.heart, minHalfWidth: 8, floor: 35, ceiling: 120);
      expect((r.low, r.high), (52.0, 68.0));
      final wild = [for (var i = 0; i < 5; i++) [20.0, 160.0]];
      final w = NormalRanges.learn(wild, DatasetNorms.heart, minHalfWidth: 8, floor: 35, ceiling: 120);
      expect((w.low, w.high), (35.0, 120.0));
    });

    test('only the latest 14 nights count', () {
      final nights = [for (var i = 0; i < 20; i++) i < 14 ? [60.0] : [200.0]];
      final r = NormalRanges.learn(nights, DatasetNorms.heart, minHalfWidth: 8, floor: 35, ceiling: 120);
      expect(r.nights, 14);
      expect(r.mean, 60);
    });

    test('mock history gives personal ranges, and normal mock packets stay inside them', () async {
      final ranges = NormalRanges.fromNights(MockRepository.nights(35));
      for (final m in [ranges.heart, ranges.breathing, ranges.temperature, ranges.humidity, ranges.eco2]) {
        expect(m.source, RangeSource.personal);
        expect(m.nights, 14);
      }
      final e = LiveAlertEngine(ranges);
      final window = await MockSensorService().watchPackets().first;
      expect([for (final p in window) ...e.check(p)], isEmpty);
    });
  });

  group('providers', () {
    late ProviderContainer c;
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      c = ProviderContainer(overrides: [prefsProvider.overrideWithValue(prefs)]);
    });
    tearDown(() => c.dispose());

    test('new alerts appear first and can be marked seen', () {
      final n = c.read(liveAlertsProvider.notifier);
      final e = LiveAlertEngine();
      e.check(_p(0));
      n.add(e.check(_p(1, occupied: false))); // bed exit
      n.add(_run(e, 2, 20, (s) => _p(s, hr: 120))); // fast heart rate
      final list = c.read(liveAlertsProvider);
      expect(list.map((a) => a.kind), [LiveAlertKind.heartHigh, LiveAlertKind.bedExit]);
      expect(c.read(unseenLiveAlertsProvider), hasLength(2));
      n.markSeen(list.first.id);
      expect(c.read(unseenLiveAlertsProvider), hasLength(1));
      n.markAllSeen();
      expect(c.read(unseenLiveAlertsProvider), isEmpty);
      n.clear();
      expect(c.read(liveAlertsProvider), isEmpty);
    });

    test('ranges come from the history', () {
      expect(c.read(normalRangesProvider).heart.source, RangeSource.personal);
    });

    test("starting a new session clears tonight's alerts", () {
      final n = c.read(liveAlertsProvider.notifier);
      n.add(_run(LiveAlertEngine(), 0, 20, (s) => _p(s, hr: 200)));
      expect(c.read(liveAlertsProvider), isNotEmpty);
      c.read(sessionProvider.notifier)
        ..toggle() // end
        ..toggle(); // start again
      expect(c.read(liveAlertsProvider), isEmpty);
    });
  });
}
