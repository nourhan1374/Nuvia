import 'dart:math' as math;

import '../models/sensor_packet.dart';

/// Simulates the mattress feeds until the ESP32 is connected:
///  • [watchPackets] – one [SensorPacket] per second (rolling window)
///  • [watchAccel]   – raw ADXL355 samples at 50 Hz, delivered every 100 ms
///
/// Replace both with WebSocket streams that parse the JSON documented in the
/// README (see [SensorPacket.fromJson]); the UI does not need to change.
class MockSensorService {
  MockSensorService({this.windowSize = 60, this.accelWindow = 200});

  final int windowSize;
  final int accelWindow;
  final _rnd = math.Random();
  final List<SensorPacket> _packets = [];
  final List<Accel> _accel = [];

  int _tick = 0;
  int _snores = 0;
  int _coughs = 0;
  double _hr = 62;
  double _rr = 15;
  double _accelT = 0;
  double _breathPhase = 0;
  double _beatPhase = 0;
  int _turning = 0;
  int _exits = 0;

  // ───────────── 1 Hz packets ─────────────
  Stream<List<SensorPacket>> watchPackets() async* {
    if (_packets.isEmpty) {
      final now = DateTime.now();
      for (var i = 0; i < windowSize; i++) {
        _packets.add(_next(now.subtract(Duration(seconds: windowSize - i))));
      }
    }
    yield List<SensorPacket>.unmodifiable(_packets);
    yield* Stream<List<SensorPacket>>.periodic(const Duration(seconds: 1), (_) {
      _packets.add(_next(DateTime.now()));
      if (_packets.length > windowSize) _packets.removeAt(0);
      return List<SensorPacket>.unmodifiable(_packets);
    });
  }

  SensorPacket _next(DateTime time) {
    _tick++;
    final t = _tick.toDouble();
    // A short trip out of bed: about a minute after opening, then every 5 min.
    final phase = _tick % 300;
    final away = phase >= 120 && phase < 135;
    if (phase == 120) _exits++;
    // A spell of fast heart rate while lying still (about two minutes after
    // opening, then every 5 min), so the automatic alerts can be seen.
    final racing = phase >= 170 && phase < 200;
    if (!away && !racing && _tick % 17 == 0) _turning = 3; // a short turn-over every ~17 s
    final moving = !away && _turning > 0;
    if (_turning > 0) _turning--;

    _hr = 61 + 4 * math.sin(t / 11) + _rnd.nextDouble() * 1.6 + (moving ? 7 : 0) + (racing ? 24 : 0);
    _rr = 15 + 1.3 * math.sin(t / 14) + _rnd.nextDouble() * 0.5;

    final snoring = !away && !moving && math.sin(t / 6) > 0.55;
    if (snoring && _rnd.nextDouble() < 0.3) _snores++;
    final cough = _rnd.nextDouble() < 0.012;
    if (cough) _coughs++;

    final base = [14.0, 16.5, 11.0, 12.5];
    final fsr = List<double>.generate(kFsrZones.length, (i) {
      final b = base[i % base.length];
      final shift = moving ? (i.isEven ? -3.0 : 3.0) * math.sin(t) : 0.0;
      if (away) return _rnd.nextDouble() * 0.2; // empty bed: just sensor noise
      return math.max(0.0, b + shift + (_rnd.nextDouble() - 0.5) * 0.8);
    });

    return SensorPacket(
      time: time,
      heartRate: _hr,
      respiration: _rr,
      movement: away ? 0 : (moving ? 0.55 + _rnd.nextDouble() * 0.4 : _rnd.nextDouble() * 0.12),
      accelRms: away ? 0.8 + _rnd.nextDouble() * 0.4 : (moving ? 18 + _rnd.nextDouble() * 10 : 3.5 + _rnd.nextDouble()),
      fsrKg: fsr,
      occupied: !away,
      bedExits: _exits,
      soundDb: (snoring ? 48 : 33) + 4 * math.sin(t / 2.5) + (cough ? 18 : 0) + _rnd.nextDouble() * 2,
      snoringNow: snoring,
      snoreCount: _snores,
      coughCount: _coughs,
      temperature: 23.2 + 0.6 * math.sin(t / 45),
      humidity: 47 + 3 * math.sin(t / 37),
      tvoc: (140 + 60 * math.sin(t / 28) + _rnd.nextInt(20)).round(),
      eco2: (620 + 90 * math.sin(t / 33) + _rnd.nextInt(25)).round(),
      rssi: -52 - _rnd.nextInt(8),
    );
  }

  // ───────────── 50 Hz raw ADXL355 ─────────────
  Stream<List<Accel>> watchAccel() async* {
    if (_accel.isEmpty) {
      for (var i = 0; i < accelWindow; i++) {
        _accel.add(_sample());
      }
    }
    yield List<Accel>.unmodifiable(_accel);
    yield* Stream<List<Accel>>.periodic(const Duration(milliseconds: 100), (_) {
      for (var i = 0; i < 5; i++) {
        _accel.add(_sample());
      }
      while (_accel.length > accelWindow) {
        _accel.removeAt(0);
      }
      return List<Accel>.unmodifiable(_accel);
    });
  }

  /// One 20 ms sample: breathing (low-frequency chest motion) + BCG beat
  /// impulses + sensor noise, gravity removed.
  Accel _sample() {
    const dt = 0.02;
    _accelT += dt;
    _breathPhase += dt * _rr / 60;
    _beatPhase += dt * _hr / 60;
    final breath = math.sin(_breathPhase * math.pi * 2);
    final bp = _beatPhase - _beatPhase.floorToDouble();
    final beat = 2.6 * math.exp(-math.pow((bp - 0.12) / 0.03, 2)) - 1.2 * math.exp(-math.pow((bp - 0.2) / 0.04, 2));
    final turn = _turning > 0 ? 14 * math.sin(_accelT * 9) : 0.0;
    double n() => (_rnd.nextDouble() - 0.5) * 0.6;
    return Accel(
      0.8 * breath + 0.3 * beat + turn * 0.6 + n(),
      0.4 * breath + 0.2 * beat + turn * 0.3 + n(),
      4.0 * breath + beat + turn + n(),
    );
  }
}
