import '../models/sleep_night.dart';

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

  /// One row per night: the summary values.
  static String summary(List<SleepNight> nights) {
    final b = StringBuffer()
      ..writeln('date,bedtime,wake_time,score,quality,time_in_bed_min,sleep_min,efficiency_pct,'
          'deep_min,light_min,rem_min,awake_min,hr_avg_bpm,hr_min_bpm,hr_max_bpm,breaths_per_min,'
          'temperature_c,humidity_pct,tvoc_ppb,sound_db,snore_events,cough_events,bed_exits,avg_load_kg');
    for (final n in nights) {
      b.writeln([
        _d(n.date),
        _hm(n.bedtime),
        _hm(n.wakeTime),
        n.score,
        n.qualityLabel,
        n.timeInBedMin,
        n.durationMin,
        _n(n.efficiency * 100),
        _n(n.stageMinutes(SleepStage.deep), 0),
        _n(n.stageMinutes(SleepStage.light), 0),
        _n(n.stageMinutes(SleepStage.rem), 0),
        n.awakeMin,
        _n(n.hrAvg),
        _n(n.hrMin),
        _n(n.hrMax),
        _n(n.respAvg),
        _n(n.tempAvg),
        _n(n.humidityAvg),
        _n(n.tvocAvg, 0),
        _n(n.soundAvg),
        n.snoreEvents,
        n.coughEvents,
        n.bedExits,
        _n(n.avgLoadKg),
      ].join(','));
    }
    return b.toString();
  }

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
