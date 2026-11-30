import 'dart:math' as math;

/// One recorded night for a patient (shared with the doctor by consent).
class PatientNight {
  const PatientNight({
    required this.date,
    required this.score,
    required this.hours,
    required this.bedtime,
    required this.wake,
    required this.deepPct,
    required this.remPct,
    required this.awakenings,
    required this.heartRate,
    required this.respiration,
    required this.snoreEvents,
    required this.coughEvents,
    this.note,
  });

  final DateTime date; // the morning the night ended
  final int score; // 0..100
  final double hours;
  final String bedtime;
  final String wake;
  final int deepPct;
  final int remPct;
  final int awakenings;
  final int heartRate; // bpm (ADXL355)
  final int respiration; // breaths/min (ADXL355)
  final int snoreEvents; // INMP441
  final int coughEvents; // INMP441
  final String? note; // set when a Guardian flagged something
}

class DoctorPatient {
  const DoctorPatient({
    required this.id,
    required this.name,
    required this.age,
    required this.sex,
    required this.condition,
    required this.modeId,
    required this.consented,
    required this.nights,
  });

  final String id;
  final String name;
  final int age;
  final String sex;
  final String condition;

  /// The sleep mode this patient currently uses (id from MockRepository.modes).
  final String modeId;
  final bool consented;

  /// Newest first. Empty until the patient consents.
  final List<PatientNight> nights;

  String get initials {
    final parts = name.split(' ').where((s) => s.isNotEmpty).toList();
    return parts.take(2).map((s) => s[0].toUpperCase()).join();
  }

  double _avg(num Function(PatientNight) f) =>
      nights.isEmpty ? 0 : nights.map(f).fold<double>(0, (a, b) => a + b) / nights.length;

  double get avgScore => _avg((n) => n.score);
  double get avgHours => _avg((n) => n.hours);
  double get avgDeep => _avg((n) => n.deepPct);
  double get avgRem => _avg((n) => n.remPct);
  double get avgAwakenings => _avg((n) => n.awakenings);
  double get avgHeart => _avg((n) => n.heartRate);
  double get avgResp => _avg((n) => n.respiration);
  double get avgSnore => _avg((n) => n.snoreEvents);

  PatientNight? get lastNight => nights.isEmpty ? null : nights.first;
  int get flaggedCount => nights.where((n) => n.note != null).length;
  int get recentAlerts => nights.take(7).where((n) => n.note != null).length;

  /// Oldest first, ready for charts.
  List<double> get scoreSeries => nights.reversed.map((n) => n.score.toDouble()).toList();
}

const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

String niceDate(DateTime d) => '${_weekdays[d.weekday - 1]}, ${d.day} ${_months[d.month - 1]}';

String _hm(int minutes) {
  final m = minutes % 1440;
  return '${(m ~/ 60).toString().padLeft(2, '0')}:${(m % 60).toString().padLeft(2, '0')}';
}

/// Static demo data (front-end only). Replace with API calls later.
class DoctorData {
  DoctorData._();

  static final List<DoctorPatient> patients = [
    DoctorPatient(
      id: 'sara',
      name: 'Sara Ahmed',
      age: 34,
      sex: 'Female',
      condition: 'Asthma monitoring',
      modeId: 'standard',
      consented: true,
      nights: _gen(11, score: 84, hours: 7.5, hr: 60, resp: 14, snore: 5, flagged: false),
    ),
    DoctorPatient(
      id: 'omar',
      name: 'Omar Hassan',
      age: 58,
      sex: 'Male',
      condition: 'Sleep apnea follow-up',
      modeId: 'elderly',
      consented: true,
      nights: _gen(23, score: 66, hours: 6.3, hr: 66, resp: 17, snore: 28, flagged: true),
    ),
    DoctorPatient(
      id: 'lina',
      name: 'Lina Mostafa',
      age: 21,
      sex: 'Female',
      condition: 'Insomnia',
      modeId: 'student',
      consented: true,
      nights: _gen(35, score: 71, hours: 6.6, hr: 64, resp: 15, snore: 3, flagged: false),
    ),
    DoctorPatient(
      id: 'youssef',
      name: 'Youssef Adel',
      age: 27,
      sex: 'Male',
      condition: 'Training recovery',
      modeId: 'athlete',
      consented: true,
      nights: _gen(47, score: 88, hours: 8.0, hr: 54, resp: 13, snore: 2, flagged: false),
    ),
    DoctorPatient(
      id: 'nadia',
      name: 'Nadia Farouk',
      age: 45,
      sex: 'Female',
      condition: 'Shift-work fatigue',
      modeId: 'shift',
      consented: true,
      nights: _gen(59, score: 62, hours: 5.9, hr: 68, resp: 16, snore: 9, flagged: true),
    ),
    const DoctorPatient(
      id: 'karim',
      name: 'Karim Nabil',
      age: 63,
      sex: 'Male',
      condition: 'Waiting for consent',
      modeId: 'elderly',
      consented: false,
      nights: [],
    ),
  ];

  static DoctorPatient? byId(String id) {
    for (final p in patients) {
      if (p.id == id) return p;
    }
    return null;
  }

  static List<PatientNight> _gen(
    int seed, {
    required int score,
    required double hours,
    required int hr,
    required int resp,
    required int snore,
    required bool flagged,
  }) {
    final r = math.Random(seed);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    return List.generate(14, (i) {
      final bad = flagged && i % 4 == 1;
      final s = (score + r.nextInt(15) - 7 - (bad ? 14 : 0)).clamp(35, 98).toInt();
      final h = (hours + (r.nextDouble() - 0.5) * 1.6 - (bad ? 0.8 : 0)).clamp(4.5, 9.5).toDouble();
      final bedMin = 21 * 60 + 45 + r.nextInt(120);
      final wakeMin = bedMin + (h * 60).round() + 8;
      return PatientNight(
        date: today.subtract(Duration(days: i)),
        score: s,
        hours: double.parse(h.toStringAsFixed(1)),
        bedtime: _hm(bedMin),
        wake: _hm(wakeMin),
        deepPct: 16 + r.nextInt(9) - (s < 60 ? 4 : 0),
        remPct: 18 + r.nextInt(8),
        awakenings: s >= 80 ? r.nextInt(2) : 1 + r.nextInt(4),
        heartRate: hr + r.nextInt(5) - 2,
        respiration: resp + r.nextInt(3) - 1 + (bad ? 2 : 0),
        snoreEvents: math.max(0, snore + r.nextInt(12) - 4 + (bad ? 14 : 0)),
        coughEvents: math.max(0, (bad ? 6 : 1) + r.nextInt(3)),
        note: bad ? 'Irregular breathing pattern flagged by the Guardian' : null,
      );
    });
  }
}
