import '../models/sleep_night.dart';
import 'csv_export.dart';

/// Builds CSV files from recorded nights. Values use a dot for decimals and
/// commas between columns, so Excel and Google Sheets open them directly.
class SleepCsv {
  SleepCsv._();

  static String _d(DateTime t) =>
      '${t.year}-${_two(t.month)}-${_two(t.day)}';
  static String _hm(DateTime t) => '${_two(t.hour)}:${_two(t.minute)}';
  static String _two(int v) => v.toString().padLeft(2, '0');
  static String _n(double v, [int digits = 1]) => v.toStringAsFixed(digits);

  /// Today's date for file names, e.g. 2026-12-04.
  static String today() => _d(DateTime.now());

  /// One row per night: the summary values. Same columns as the report
  /// sent to the doctor (see `nightColumns` in csv_export.dart).
  static String summary(List<SleepNight> nights) => sleepNightsCsv(nights);

  /// One row per 10 minutes in bed: the raw sensor values for each night.
  static String raw(List<SleepNight> nights) {
    final b = StringBuffer()
      ..writeln('night,time,stage,heart_rate_bpm,breaths_per_min,movement,sound_db,'
          'temperature_c,humidity_pct,tvoc_ppb,eco2_ppm');
    // Oldest night first reads naturally in a spreadsheet.
    for (final n in nights.reversed) {
      final count = n.heartRate.length;
      for (var k = 0; k < count; k++) {
        final minute = k * 10.0;
        final time = n.bedtime.add(Duration(minutes: minute.round()));
        b.writeln([
          _d(n.date),
          '${_d(time)} ${_hm(time)}',
          _stageAt(n, minute).label,
          _n(n.heartRate[k]),
          _n(_at(n.respiration, k)),
          _n(_at(n.movement, k), 2),
          _n(_at(n.soundDb, k)),
          _n(_at(n.temperature, k)),
          _n(_at(n.humidity, k)),
          _n(_at(n.tvoc, k), 0),
          _n(_at(n.eco2, k), 0),
        ].join(','));
      }
    }
    return b.toString();
  }

  static double _at(List<double> l, int k) => l.isEmpty ? 0 : l[k.clamp(0, l.length - 1)];

  static SleepStage _stageAt(SleepNight n, double minute) {
    for (final s in n.stages) {
      if (minute >= s.startMin && minute < s.endMin) return s.stage;
    }
    return n.stages.isEmpty ? SleepStage.awake : n.stages.last.stage;
  }
}
