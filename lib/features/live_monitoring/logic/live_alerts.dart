/// Live alerts: rules that watch the 1 Hz mattress packets during a sleep
/// session and raise an alert when a reading stays out of range.
///
/// Pure Dart (no widgets), so every rule is unit-tested in
/// `test/live_alerts_test.dart`. The provider in
/// `state/live_alerts_provider.dart` feeds it packets and keeps the list.
library;

import '../../../core/models/sensor_packet.dart';
import '../../../core/models/sleep_night.dart';

enum LiveAlertKind {
  heartHigh,
  heartLow,
  breathingHigh,
  breathingLow,
  breathingPause,
  bedExit,
  outOfBedLong,
  airStuffy,
  roomWarm,
  roomCold,
  humidity,
  signalLost,
}

enum LiveAlertLevel { info, warning, urgent }

/// What kind of reading an alert is about.
enum LiveAlertGroup { heart, breathing, bed, room, signal }

extension LiveAlertKindX on LiveAlertKind {
  LiveAlertGroup get group => switch (this) {
        LiveAlertKind.heartHigh || LiveAlertKind.heartLow => LiveAlertGroup.heart,
        LiveAlertKind.breathingHigh || LiveAlertKind.breathingLow || LiveAlertKind.breathingPause => LiveAlertGroup.breathing,
        LiveAlertKind.bedExit || LiveAlertKind.outOfBedLong => LiveAlertGroup.bed,
        LiveAlertKind.airStuffy || LiveAlertKind.roomWarm || LiveAlertKind.roomCold || LiveAlertKind.humidity => LiveAlertGroup.room,
        LiveAlertKind.signalLost => LiveAlertGroup.signal,
      };

  /// The sensor the reading comes from, shown on each alert.
  String get sensor => switch (group) {
        LiveAlertGroup.heart || LiveAlertGroup.breathing => 'ADXL355',
        LiveAlertGroup.bed => 'FSR',
        LiveAlertGroup.signal => 'ESP32',
        LiveAlertGroup.room => this == LiveAlertKind.airStuffy ? 'SGP30' : 'SHT31',
      };
}

/// How the normal range for one reading was worked out.
enum RangeSource { personal, dataset }

/// The normal range of one reading. Alerts fire when a reading leaves it.
class MetricRange {
  const MetricRange(this.low, this.high, {required this.mean, this.source = RangeSource.dataset, this.nights = 0});
  final double low, high, mean;
  final RangeSource source;
  final int nights; // how many of the person's nights it was learned from

  bool contains(double v) => v >= low && v <= high;

  /// "your usual" or "the typical", for alert messages.
  String get whose => source == RangeSource.personal ? 'your usual' : 'the typical';
}

/// Averages from the sleep dataset, used until the person has enough nights
/// of their own. Replace with the real dataset values when the backend
/// provides them.
class DatasetNorms {
  static const heart = MetricRange(45, 85, mean: 62); // bpm, adults asleep
  static const breathing = MetricRange(10, 20, mean: 15); // breaths/min
  static const temperature = MetricRange(18, 25, mean: 21.5); // °C bedroom
  static const humidity = MetricRange(35, 60, mean: 47); // %RH
  static const eco2 = MetricRange(400, 1000, mean: 650); // ppm, upper bound only
}

/// Every reading's normal range. Learned from the person's own nights when
/// there are at least [minNights] of them (mean ± [spread] standard
/// deviations, never narrower than a set width and never past safe limits);
/// otherwise the dataset averages in [DatasetNorms]. Nobody sets these by hand.
class NormalRanges {
  const NormalRanges({
    this.heart = DatasetNorms.heart,
    this.breathing = DatasetNorms.breathing,
    this.temperature = DatasetNorms.temperature,
    this.humidity = DatasetNorms.humidity,
    this.eco2 = DatasetNorms.eco2,
  });

  final MetricRange heart, breathing, temperature, humidity, eco2;

  static const minNights = 3;
  static const maxNights = 14; // the most recent two weeks
  static const spread = 2.5;

  /// [nights] holds one list per night (e.g. heart rate every 10 min), newest first.
  static MetricRange learn(
    List<List<double>> nights,
    MetricRange fallback, {
    required double minHalfWidth,
    required double floor,
    required double ceiling,
  }) {
    final used = nights.where((n) => n.isNotEmpty).take(maxNights).toList();
    if (used.length < minNights) return fallback;
    final all = [for (final n in used) ...n];
    final mean = all.reduce((a, b) => a + b) / all.length;
    final variance = all.fold(0.0, (a, v) => a + (v - mean) * (v - mean)) / all.length;
    var half = spread * _sqrt(variance);
    if (half < minHalfWidth) half = minHalfWidth;
    final low = (mean - half).clamp(floor, ceiling).toDouble();
    final high = (mean + half).clamp(floor, ceiling).toDouble();
    return MetricRange(low, high, mean: mean, source: RangeSource.personal, nights: used.length);
  }

  factory NormalRanges.fromNights(List<SleepNight> nights) => NormalRanges(
        heart: learn([for (final n in nights) n.heartRate], DatasetNorms.heart, minHalfWidth: 8, floor: 35, ceiling: 120),
        breathing: learn([for (final n in nights) n.respiration], DatasetNorms.breathing, minHalfWidth: 3, floor: 6, ceiling: 30),
        temperature: learn([for (final n in nights) n.temperature], DatasetNorms.temperature, minHalfWidth: 2, floor: 14, ceiling: 30),
        humidity: learn([for (final n in nights) n.humidity], DatasetNorms.humidity, minHalfWidth: 8, floor: 20, ceiling: 80),
        eco2: learn([for (final n in nights) n.eco2], DatasetNorms.eco2, minHalfWidth: 150, floor: 400, ceiling: 1500),
      );
}

double _sqrt(double x) {
  if (x <= 0) return 0;
  var r = x;
  for (var i = 0; i < 30; i++) {
    r = (r + x / r) / 2;
  }
  return r;
}

class LiveAlert {
  const LiveAlert({
    required this.id,
    required this.kind,
    required this.level,
    required this.title,
    required this.message,
    required this.time,
    this.seen = false,
  });

  final String id;
  final LiveAlertKind kind;
  final LiveAlertLevel level;
  final String title;
  final String message;
  final DateTime time;
  final bool seen;

  LiveAlert markSeen() => LiveAlert(id: id, kind: kind, level: level, title: title, message: message, time: time, seen: true);
}

/// Fixed timings. Short enough to matter, long enough to ignore one noisy
/// second (BCG readings jump when the sleeper shifts).
class LiveAlertTimings {
  static const vitalsHold = Duration(seconds: 15);
  static const pauseHold = Duration(seconds: 10);
  static const roomHold = Duration(seconds: 60);
  static const outOfBedLimit = Duration(minutes: 20);
  static const signalTimeout = Duration(seconds: 10);
  static const cooldown = Duration(minutes: 10);

  /// Below this the sensor sees no breathing at all: a pause.
  static const breathPause = 4.0;
}

/// Turns packets into alerts. Alerts are automatic: a reading that leaves the
/// person's normal range ([NormalRanges]) for a while raises one, and the
/// same alert does not repeat within [LiveAlertTimings.cooldown].
class LiveAlertEngine {
  LiveAlertEngine([this.ranges = const NormalRanges()]);

  NormalRanges ranges;

  final Map<LiveAlertKind, DateTime> _outSince = {};
  final Map<LiveAlertKind, DateTime> _lastFired = {};
  bool? _wasOccupied;
  DateTime? _leftBedAt;
  int _seq = 0;

  /// Forget everything (a new sleep session started).
  void reset() {
    _outSince.clear();
    _lastFired.clear();
    _wasOccupied = null;
    _leftBedAt = null;
  }

  /// Checks one packet and returns the alerts it raises (usually none).
  List<LiveAlert> check(SensorPacket p) {
    final out = <LiveAlert>[];
    final t = p.time;
    void add(LiveAlert? a) {
      if (a != null) out.add(a);
    }

    // ── Bed (FSR)
    final occupied = p.occupied;
    if (_wasOccupied == true && !occupied) {
      _leftBedAt = t;
      add(_fire(LiveAlertKind.bedExit, t, LiveAlertLevel.info, 'Left the bed', 'You got out of bed at ${_hhmm(t)}.'));
    }
    if (occupied) _leftBedAt = null;
    _wasOccupied = occupied;
    if (!occupied && _leftBedAt != null && t.difference(_leftBedAt!) >= LiveAlertTimings.outOfBedLimit) {
      add(_fire(LiveAlertKind.outOfBedLong, t, LiveAlertLevel.warning, 'Out of bed for a while',
          'Nobody has been in bed since ${_hhmm(_leftBedAt!)}.'));
    }

    // ── Heart and breathing (ADXL355). Only while someone lies still: an
    // empty bed has no pulse to read, and movement swamps the BCG signal.
    final still = occupied && p.movement <= 0.5;
    final hr = ranges.heart, rr = ranges.breathing;
    const vh = LiveAlertTimings.vitalsHold;
    add(_hold(LiveAlertKind.heartHigh, still && p.heartRate > hr.high, t, vh, LiveAlertLevel.warning,
        'Heart rate is high', 'About ${p.heartRate.round()} bpm while resting, above ${hr.whose} ${_range(hr)} bpm.'));
    add(_hold(LiveAlertKind.heartLow, still && p.heartRate < hr.low, t, vh, LiveAlertLevel.warning,
        'Heart rate is low', 'About ${p.heartRate.round()} bpm, below ${hr.whose} ${_range(hr)} bpm.'));
    final paused = still && p.respiration < LiveAlertTimings.breathPause;
    add(_hold(LiveAlertKind.breathingPause, paused, t, LiveAlertTimings.pauseHold, LiveAlertLevel.urgent,
        'Breathing pause', 'Almost no breathing movement for over ${LiveAlertTimings.pauseHold.inSeconds} seconds.'));
    add(_hold(LiveAlertKind.breathingLow, still && !paused && p.respiration < rr.low, t, vh, LiveAlertLevel.warning,
        'Breathing is slow',
        '${p.respiration.toStringAsFixed(1)} breaths a minute, below ${rr.whose} ${_range(rr)}.'));
    add(_hold(LiveAlertKind.breathingHigh, still && p.respiration > rr.high, t, vh, LiveAlertLevel.warning,
        'Breathing is fast',
        '${p.respiration.toStringAsFixed(1)} breaths a minute, above ${rr.whose} ${_range(rr)}.'));

    // ── Room (SHT31, SGP30). Slow to change, so a longer hold.
    const hold = LiveAlertTimings.roomHold;
    final temp = ranges.temperature, hum = ranges.humidity, co2 = ranges.eco2;
    add(_hold(LiveAlertKind.airStuffy, p.eco2 > co2.high, t, hold, LiveAlertLevel.info, 'The air is stuffy',
        'eCO₂ is ${p.eco2} ppm, above ${co2.whose} ${co2.high.round()}. Opening a window or door helps.'));
    add(_hold(LiveAlertKind.roomWarm, p.temperature > temp.high, t, hold, LiveAlertLevel.info, 'The room is warm',
        '${p.temperature.toStringAsFixed(1)}°C, above ${temp.whose} ${_range(temp)}°C.'));
    add(_hold(LiveAlertKind.roomCold, p.temperature < temp.low, t, hold, LiveAlertLevel.info, 'The room is cold',
        '${p.temperature.toStringAsFixed(1)}°C, below ${temp.whose} ${_range(temp)}°C.'));
    final rh = p.humidity;
    add(_hold(LiveAlertKind.humidity, !hum.contains(rh), t, hold, LiveAlertLevel.info,
        rh < hum.low ? 'The air is dry' : 'The air is humid',
        'Humidity is ${rh.round()}%, outside ${hum.whose} ${_range(hum)}%.'));

    return out;
  }

  /// Called every few seconds. Alerts once when no packet has arrived for
  /// [LiveAlertTimings.signalTimeout].
  LiveAlert? checkSignal(DateTime now, DateTime? lastPacket) {
    if (lastPacket == null) return null;
    if (now.difference(lastPacket) < LiveAlertTimings.signalTimeout) return null;
    return _fire(LiveAlertKind.signalLost, now, LiveAlertLevel.warning, 'Mattress stopped sending',
        'No readings since ${_hhmm(lastPacket)}. Check the power and Wi-Fi.');
  }

  LiveAlert? _hold(LiveAlertKind kind, bool outOfRange, DateTime t, Duration hold, LiveAlertLevel level, String title,
      String message) {
    if (!outOfRange) {
      _outSince.remove(kind);
      return null;
    }
    final since = _outSince.putIfAbsent(kind, () => t);
    if (t.difference(since) < hold) return null;
    return _fire(kind, t, level, title, message);
  }

  LiveAlert? _fire(LiveAlertKind kind, DateTime t, LiveAlertLevel level, String title, String message) {
    final last = _lastFired[kind];
    if (last != null && t.difference(last) < LiveAlertTimings.cooldown) return null;
    _lastFired[kind] = t;
    return LiveAlert(id: 'live-${_seq++}', kind: kind, level: level, title: title, message: message, time: t);
  }
}

String _range(MetricRange r) => '${r.low.round()}–${r.high.round()}';
String _two(int n) => n.toString().padLeft(2, '0');
String _hhmm(DateTime d) => '${_two(d.hour)}:${_two(d.minute)}';
