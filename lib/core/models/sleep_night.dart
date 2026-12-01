import 'dart:math' as math;

/// Estimated from ADXL355 movement/heart rate + FSR occupancy.
enum SleepStage { awake, rem, light, deep }

extension SleepStageX on SleepStage {
  String get label => switch (this) {
        SleepStage.awake => 'Awake',
        SleepStage.rem => 'REM',
        SleepStage.light => 'Light',
        SleepStage.deep => 'Deep',
      };
}

class StageSegment {
  const StageSegment(this.stage, this.startMin, this.durationMin);
  final SleepStage stage;
  final double startMin;
  final double durationMin;
  double get endMin => startMin + durationMin;
}

/// One recorded night. Every series has one value per 10 minutes in bed.
class SleepNight {
  const SleepNight({
    required this.date,
    required this.score,
    required this.timeInBedMin,
    required this.bedtime,
    required this.stages,
    required this.heartRate,
    required this.respiration,
    required this.movement,
    required this.soundDb,
    required this.temperature,
    required this.humidity,
    required this.tvoc,
    required this.eco2,
    required this.snoreEvents,
    required this.coughEvents,
    required this.bedExits,
    required this.avgLoadKg,
  });

  final DateTime date; // the morning the night ended
  final int score;
  final int timeInBedMin; // FSR occupancy
  final DateTime bedtime;
  final List<StageSegment> stages;

  // ADXL355
  final List<double> heartRate;
  final List<double> respiration;
  final List<double> movement; // 0..1
  // INMP441
  final List<double> soundDb;
  final int snoreEvents;
  final int coughEvents;
  // SHT31
  final List<double> temperature;
  final List<double> humidity;
  // SGP30
  final List<double> tvoc;
  final List<double> eco2;
  // FSR
  final int bedExits;
  final double avgLoadKg;

  DateTime get wakeTime => bedtime.add(Duration(minutes: timeInBedMin));

  int get awakeMin => stages
      .where((s) => s.stage == SleepStage.awake)
      .fold(0.0, (a, s) => a + s.durationMin)
      .round();

  int get durationMin => timeInBedMin - awakeMin;
  double get efficiency => durationMin / timeInBedMin;

  double stageMinutes(SleepStage st) =>
      stages.where((s) => s.stage == st).fold(0.0, (a, s) => a + s.durationMin);

  static double _avg(List<double> l) => l.reduce((a, b) => a + b) / l.length;

  double get hrMin => heartRate.reduce(math.min);
  double get hrMax => heartRate.reduce(math.max);
  double get hrAvg => _avg(heartRate);
  double get respAvg => _avg(respiration);
  double get tempAvg => _avg(temperature);
  double get humidityAvg => _avg(humidity);
  double get tvocAvg => _avg(tvoc);
  double get soundAvg => _avg(soundDb);
  int get restlessMoments => movement.where((m) => m > 0.45).length;

  String get durationLabel => '${durationMin ~/ 60}h ${durationMin % 60}m';

  String get qualityLabel => score >= 85
      ? 'Excellent'
      : score >= 70
          ? 'Good'
          : score >= 55
              ? 'Fair'
              : 'Restless';
}
