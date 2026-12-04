/// Live data from the NUVIA mattress (ESP32). One packet per second, plus a
/// separate fast stream of raw ADXL355 samples for the live accelerometer chart.
///
/// Sensors:
///  • ADXL355  – 3-axis accelerometer under the mattress. Ballistocardiography
///               (BCG) gives heart rate, breathing rate and body movement.
///  • FSR      – force-sensitive resistors: occupancy, load per zone (kg, shown
///               to users as body pressure in mmHg), bed exits.
///  • INMP441  – I²S MEMS microphone: sound level, snoring, coughing.
///  • SHT31    – temperature & relative humidity.
///  • SGP30    – air quality: TVOC (ppb) and eCO₂ (ppm).
library;

/// FSR zones on the mattress. Change this list to match your wiring — every
/// chart adapts to the number of channels automatically.
const kFsrZones = ['Upper left', 'Upper right', 'Lower left', 'Lower right'];

/// Estimated skin-contact area over one FSR zone, in m². An adult lying down
/// touches about 0.3 m² of mattress, split over the four zones. Used to turn
/// each zone's load (what the FSRs measure) into body pressure in mmHg.
/// Replace with a per-user calibration once the backend provides one.
const double kFsrZoneContactAreaM2 = 0.075;

/// Below this average pressure the bed counts as empty (about 5 kg in total).
const double kOccupiedPressureMmHg = 1.0;

/// Load on one zone (kg) -> average contact pressure on that zone (mmHg).
/// 1 mmHg = 133.322 Pa; force = kg × 9.80665 m/s².
double loadKgToMmHg(double kg, {double areaM2 = kFsrZoneContactAreaM2}) =>
    kg * 9.80665 / areaM2 / 133.322;

/// Total load over all zones (kg) -> average body pressure (mmHg).
double totalLoadToMmHg(double totalKg, {int zones = 4}) => loadKgToMmHg(totalKg / zones);

class Accel {
  const Accel(this.x, this.y, this.z);
  final double x, y, z; // milli-g, gravity removed (high-pass filtered)
}

class SensorPacket {
  const SensorPacket({
    required this.time,
    required this.heartRate,
    required this.respiration,
    required this.movement,
    required this.accelRms,
    required this.fsrKg,
    required this.occupied,
    required this.bedExits,
    required this.soundDb,
    required this.snoringNow,
    required this.snoreCount,
    required this.coughCount,
    required this.temperature,
    required this.humidity,
    required this.tvoc,
    required this.eco2,
    required this.rssi,
  });

  final DateTime time;

  // ADXL355 (derived on the ESP32 / backend)
  final double heartRate; // BPM, from BCG
  final double respiration; // breaths/min, from low-frequency chest motion
  final double movement; // 0..1 activity index
  final double accelRms; // milli-g RMS over the last second

  // FSR
  final List<double> fsrKg; // estimated load per zone (kg)
  final bool occupied;
  final int bedExits; // this session

  // INMP441
  final double soundDb; // dB SPL (A-weighted estimate)
  final bool snoringNow;
  final int snoreCount; // this session
  final int coughCount; // this session

  // SHT31
  final double temperature; // °C
  final double humidity; // %RH

  // SGP30
  final int tvoc; // ppb
  final int eco2; // ppm

  // Link
  final int rssi; // Wi-Fi dBm

  double get totalLoad => fsrKg.fold(0.0, (a, b) => a + b);

  /// Body pressure on each zone (mmHg), from that zone's load.
  List<double> get fsrMmHg => [for (final kg in fsrKg) loadKgToMmHg(kg)];

  /// Average body pressure over all zones (mmHg) — the "Body pressure" reading.
  double get bodyPressure => fsrKg.isEmpty ? 0 : totalLoadToMmHg(totalLoad, zones: fsrKg.length);

  /// Highest zone pressure (mmHg): where the body presses hardest.
  double get peakPressure => fsrKg.isEmpty ? 0 : fsrMmHg.reduce((a, b) => a > b ? a : b);

  /// −1 (all left) … +1 (all right)
  double get balance {
    var l = 0.0, r = 0.0;
    for (var i = 0; i < fsrKg.length; i++) {
      if (i.isEven) {
        l += fsrKg[i];
      } else {
        r += fsrKg[i];
      }
    }
    final t = l + r;
    return t == 0 ? 0 : (r - l) / t;
  }

  String get airLabel => tvoc < 220
      ? 'Good'
      : tvoc < 660
          ? 'Moderate'
          : 'Poor';

  String get restLabel => movement > 0.5
      ? 'Moving'
      : movement > 0.2
          ? 'Restless'
          : 'Still';

  factory SensorPacket.fromJson(Map<String, dynamic> j) {
    final adxl = j['adxl355'] as Map<String, dynamic>;
    final fsr = j['fsr'] as Map<String, dynamic>;
    final mic = j['inmp441'] as Map<String, dynamic>;
    final sht = j['sht31'] as Map<String, dynamic>;
    final sgp = j['sgp30'] as Map<String, dynamic>;
    double d(Object? v) => (v as num).toDouble();
    return SensorPacket(
      time: DateTime.parse(j['timestamp'] as String),
      heartRate: d(adxl['heart_rate']),
      respiration: d(adxl['respiration_rate']),
      movement: d(adxl['movement']),
      accelRms: d(adxl['rms_mg']),
      fsrKg: (fsr['load_kg'] as List).map(d).toList(),
      occupied: fsr['occupied'] as bool,
      bedExits: (fsr['bed_exits'] as num).toInt(),
      soundDb: d(mic['db']),
      snoringNow: mic['snoring'] as bool,
      snoreCount: (mic['snore_count'] as num).toInt(),
      coughCount: (mic['cough_count'] as num).toInt(),
      temperature: d(sht['temperature']),
      humidity: d(sht['humidity']),
      tvoc: (sgp['tvoc'] as num).toInt(),
      eco2: (sgp['eco2'] as num).toInt(),
      rssi: (j['rssi'] as num?)?.toInt() ?? -60,
    );
  }
}
