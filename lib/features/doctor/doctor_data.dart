import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';

// ───────────────────────── Reference values ─────────────────────────

/// Sleep stages, indexed 0 awake · 1 REM · 2 light · 3 deep.
const kStageNames = ['Awake', 'REM', 'Light', 'Deep'];
const kStageColors = [AppColors.amber, AppColors.pink, AppColors.sky, AppColors.violet];

/// Breathing-disturbance index bands (events per hour). The index is estimated
/// from the ADXL355 breathing signal; the bands follow the usual AHI cut-offs.
String rdiBand(double v) => v >= 30
    ? 'Severe'
    : v >= 15
        ? 'Moderate'
        : v >= 5
            ? 'Mild'
            : 'Normal';

Color rdiColor(double v) => v >= 30
    ? AppColors.coral
    : v >= 15
        ? AppColors.amber
        : v >= 5
            ? AppColors.sky
            : AppColors.mint;

enum RiskLevel {
  low('Low risk', 'Low', AppColors.mint, Icons.verified_rounded),
  moderate('Moderate risk', 'Moderate', AppColors.amber, Icons.report_rounded),
  high('High risk', 'High', AppColors.coral, Icons.priority_high_rounded);

  const RiskLevel(this.label, this.short, this.color, this.icon);
  final String label;
  final String short; // for tight spaces
  final Color color;
  final IconData icon;
}

enum AlertLevel {
  critical('Critical', AppColors.coral, Icons.error_rounded),
  warning('Warning', AppColors.amber, Icons.warning_amber_rounded),
  info('Info', AppColors.sky, Icons.info_rounded);

  const AlertLevel(this.label, this.color, this.icon);
  final String label;
  final Color color;
  final IconData icon;
}

/// Per-patient alert thresholds the doctor can tune. They only change which
/// alerts are raised; the risk score always uses the standard values.
class AlertThresholds {
  const AlertThresholds({
    this.rdiWarn = 15,
    this.rdiCritical = 30,
    this.hrSpike = 115,
    this.shortSleep = 5,
    this.cough = 8,
    this.bedExits = 4,
  });

  final double rdiWarn; // events/h → warning
  final double rdiCritical; // events/h → critical
  final double hrSpike; // bpm
  final double shortSleep; // hours
  final double cough; // episodes per night
  final double bedExits; // per night

  bool get isDefault =>
      rdiWarn == 15 && rdiCritical == 30 && hrSpike == 115 && shortSleep == 5 && cough == 8 && bedExits == 4;

  AlertThresholds copyWith({
    double? rdiWarn,
    double? rdiCritical,
    double? hrSpike,
    double? shortSleep,
    double? cough,
    double? bedExits,
  }) =>
      AlertThresholds(
        rdiWarn: rdiWarn ?? this.rdiWarn,
        rdiCritical: rdiCritical ?? this.rdiCritical,
        hrSpike: hrSpike ?? this.hrSpike,
        shortSleep: shortSleep ?? this.shortSleep,
        cough: cough ?? this.cough,
        bedExits: bedExits ?? this.bedExits,
      );
}

// ───────────────────────── Statistics ─────────────────────────

/// Least-squares line through [ys] (x = 0, 1, 2 …) and the residual spread.
({double slope, double intercept, double sigma}) linearFit(List<double> ys) {
  final n = ys.length;
  if (n < 2) return (slope: 0.0, intercept: n == 1 ? ys.first : 0.0, sigma: 0.0);
  final mx = (n - 1) / 2;
  final my = ys.reduce((a, b) => a + b) / n;
  var sxy = 0.0;
  var sxx = 0.0;
  for (var i = 0; i < n; i++) {
    sxy += (i - mx) * (ys[i] - my);
    sxx += (i - mx) * (i - mx);
  }
  final slope = sxx == 0 ? 0.0 : sxy / sxx;
  final intercept = my - slope * mx;
  var ss = 0.0;
  for (var i = 0; i < n; i++) {
    final e = ys[i] - (intercept + slope * i);
    ss += e * e;
  }
  final sigma = n > 2 ? math.sqrt(ss / (n - 2)) : 0.0;
  return (slope: slope, intercept: intercept, sigma: sigma);
}

/// Pearson correlation coefficient (−1 … 1); 0 when undefined.
double pearson(List<double> a, List<double> b) {
  final n = math.min(a.length, b.length);
  if (n < 3) return 0;
  final ma = a.take(n).reduce((x, y) => x + y) / n;
  final mb = b.take(n).reduce((x, y) => x + y) / n;
  var sab = 0.0;
  var saa = 0.0;
  var sbb = 0.0;
  for (var i = 0; i < n; i++) {
    sab += (a[i] - ma) * (b[i] - mb);
    saa += (a[i] - ma) * (a[i] - ma);
    sbb += (b[i] - mb) * (b[i] - mb);
  }
  if (saa == 0 || sbb == 0) return 0;
  return sab / math.sqrt(saa * sbb);
}

/// A relationship between two nightly measures for one patient.
class Correlation {
  const Correlation({
    required this.title,
    required this.r,
    required this.xs,
    required this.ys,
    required this.cause,
    required this.upText,
    required this.downText,
  });

  final String title;
  final double r;
  final List<double> xs;
  final List<double> ys;
  final String cause; // "More snoring"
  final String upText; // "more breathing disturbances"
  final String downText; // "fewer breathing disturbances"

  String get strength {
    final a = r.abs();
    if (a >= 0.6) return 'Strong';
    if (a >= 0.3) return 'Moderate';
    return 'Weak';
  }

  String get sentence => r.abs() < 0.3 ? 'No clear link in this period.' : '$cause goes with ${r > 0 ? upText : downText}.';
}

// ───────────────────────── Date helpers ─────────────────────────

const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

DateTime _today() => dayAgo(0);

/// Midnight [days] days ago (negative = in the future). Built from the
/// calendar date, so it stays correct across daylight-saving changes.
DateTime dayAgo(int days) {
  final n = DateTime.now();
  return DateTime(n.year, n.month, n.day - days);
}

String _two(int n) => n.toString().padLeft(2, '0');

String niceDate(DateTime d) => '${_weekdays[d.weekday - 1]}, ${d.day} ${_months[d.month - 1]}';

String shortDate(DateTime d) => '${d.day} ${_months[d.month - 1]}';

/// Minutes after 18:00 → "23:40".
String clockFrom18(int minutes) {
  final m = (minutes + 18 * 60) % 1440;
  return '${_two(m ~/ 60)}:${_two(m % 60)}';
}

/// "Today · 14:00", "Tomorrow · 09:30", "Fri, 4 Dec · 11:15".
String visitLabel(DateTime d) {
  final diff = (DateTime(d.year, d.month, d.day).difference(_today()).inHours / 24).round();
  final day = diff == 0
      ? 'Today'
      : diff == 1
          ? 'Tomorrow'
          : niceDate(d);
  return '$day · ${_two(d.hour)}:${_two(d.minute)}';
}

String syncAgo(int hours) {
  if (hours < 1) return 'Synced just now';
  if (hours < 24) return 'Synced $hours h ago';
  return 'Synced ${hours ~/ 24} d ago';
}

// ───────────────────────── Models ─────────────────────────

/// One recorded night for a patient (shared with the doctor by consent).
class PatientNight {
  const PatientNight({
    required this.date,
    required this.score,
    required this.hours,
    required this.bedMin,
    required this.inBedMin,
    required this.latencyMin,
    required this.efficiency,
    required this.deepPct,
    required this.remPct,
    required this.awakePct,
    required this.awakenings,
    required this.bedExits,
    required this.heartRate,
    required this.hrMin,
    required this.hrMax,
    required this.respiration,
    required this.rdi,
    required this.movement,
    required this.snoreMin,
    required this.coughEvents,
    required this.roomTemp,
    required this.humidity,
    required this.co2,
    required this.seed,
    this.note,
  });

  final DateTime date; // the morning the night ended
  final int score; // 0..100
  final double hours; // time asleep
  final int bedMin; // lights-out, minutes after 18:00 the evening before
  final int inBedMin; // lights-out → out of bed
  final int latencyMin; // time to fall asleep
  final int efficiency; // % of time in bed spent asleep
  final int deepPct;
  final int remPct;
  final int awakePct;
  final int awakenings;
  final int bedExits; // FSR
  final int heartRate; // average bpm (ADXL355 BCG)
  final int hrMin;
  final int hrMax;
  final int respiration; // breaths/min (ADXL355)
  final double rdi; // breathing disturbances per hour (estimated)
  final int movement; // 0..100 restlessness index (ADXL355 RMS)
  final int snoreMin; // INMP441
  final int coughEvents; // INMP441
  final double roomTemp; // SHT31 °C
  final int humidity; // SHT31 %
  final int co2; // SGP30 eCO₂ ppm
  final int seed;
  final String? note; // set when a Guardian flagged something

  int get lightPct => 100 - deepPct - remPct - awakePct;
  int get wakeMin => bedMin + inBedMin;
  String get bedtime => clockFrom18(bedMin);
  String get wake => clockFrom18(wakeMin);

  /// Sleep-stage timeline as (stage, minutes) blocks covering the whole time
  /// in bed. Stage: 0 awake · 1 REM · 2 light · 3 deep.
  List<(int, int)> get hypnogram {
    final r = math.Random(seed);
    final out = <(int, int)>[(0, latencyMin)];
    var t = latencyMin;
    final end = inBedMin - 6;
    var cycle = 0;
    var wakesLeft = awakenings;
    void add(int stage, int minutes) {
      if (t >= end || minutes <= 0) return;
      final m = math.min(minutes, end - t);
      out.add((stage, m));
      t += m;
    }

    while (t < end) {
      final early = cycle < 2;
      add(2, 18 + r.nextInt(14));
      add(3, early ? 25 + r.nextInt(20) : 5 + r.nextInt(12));
      add(2, 10 + r.nextInt(10));
      add(1, 10 + cycle * 6 + r.nextInt(10));
      if (wakesLeft > 0 && r.nextBool()) {
        add(0, 2 + r.nextInt(6));
        wakesLeft--;
      }
      cycle++;
    }
    out.add((0, inBedMin - t));
    return out;
  }
}

/// An automatically generated alert for the doctor to review.
class DoctorAlert {
  const DoctorAlert({
    required this.id,
    required this.patient,
    required this.level,
    required this.icon,
    required this.title,
    required this.detail,
    required this.date,
  });

  final String id;
  final DoctorPatient patient;
  final AlertLevel level;
  final IconData icon;
  final String title;
  final String detail;
  final DateTime date;
}

/// One line of the automated clinical summary.
class ClinicalFinding {
  const ClinicalFinding(this.title, this.detail, this.color, this.icon);
  final String title;
  final String detail;
  final Color color;
  final IconData icon;
}

class ClinicalNote {
  const ClinicalNote({required this.date, required this.text, this.tag = 'Note', this.author = 'You'});
  final DateTime date;
  final String text;
  final String tag;
  final String author;
}

class CareTask {
  const CareTask(this.title, {this.done = false});
  final String title;
  final bool done;

  CareTask toggled() => CareTask(title, done: !done);
}

class DoctorPatient {
  DoctorPatient({
    required this.id,
    required this.name,
    required this.age,
    required this.sex,
    required this.condition,
    required this.modeId,
    required this.consented,
    required this.nights,
    this.mrn = '',
    this.phone = '',
    this.heightCm = 0,
    this.weightKg = 0,
    this.diagnoses = const [],
    this.medications = const [],
    this.allergies = const [],
    this.consentScopes = const [],
    this.sharedSince,
    this.nextVisit,
    this.goalHours = 8,
    this.lastSyncHours = 0,
    this.invitedDaysAgo = 0,
  });

  final String id;
  final String name;
  final int age;
  final String sex;
  final String condition;

  /// The sleep mode this patient currently uses (id from MockRepository.modes).
  final String modeId;
  final bool consented;

  /// Newest first (up to 30 nights, with gaps when the mattress was not used).
  /// Empty until the patient consents.
  final List<PatientNight> nights;

  final String mrn; // medical record number
  final String phone;
  final int heightCm;
  final int weightKg;
  final List<String> diagnoses;
  final List<String> medications;
  final List<String> allergies;
  final List<String> consentScopes; // what the patient agreed to share
  final DateTime? sharedSince;
  final DateTime? nextVisit;
  final double goalHours;
  final int lastSyncHours;
  final int invitedDaysAgo; // pending patients only

  String get initials {
    final parts = name.split(' ').where((s) => s.isNotEmpty).toList();
    return parts.take(2).map((s) => s[0].toUpperCase()).join();
  }

  double get bmi => heightCm <= 0 ? 0 : weightKg / math.pow(heightCm / 100, 2);

  // ── Windows

  // Nights never change during a session, so everything derived from them is
  // worked out once and kept. Screens read these many times per frame.
  final _windows = <int, List<PatientNight>>{};

  /// Nights recorded in the last [days] calendar days, newest first (read-only).
  List<PatientNight> withinDays(int days) => _windows.putIfAbsent(days, () {
        final cutoff = dayAgo(days);
        return List.unmodifiable(nights.where((n) => n.date.isAfter(cutoff)));
      });

  List<PatientNight> get thisWeek => withinDays(7);

  late final List<PatientNight> lastWeek = List.unmodifiable(
    withinDays(14).where((n) => !n.date.isAfter(dayAgo(7))),
  );

  static double avgOf(List<PatientNight> list, num Function(PatientNight) f) =>
      list.isEmpty ? 0 : list.map(f).fold<double>(0, (a, b) => a + b) / list.length;

  double avg(num Function(PatientNight) f, [int days = 14]) => avgOf(withinDays(days), f);

  /// This week's average minus last week's (0 when either week has no data).
  double weekDelta(num Function(PatientNight) f) {
    final a = thisWeek;
    final b = lastWeek;
    if (a.isEmpty || b.isEmpty) return 0;
    return avgOf(a, f) - avgOf(b, f);
  }

  double get avgScore => avg((n) => n.score);
  double get avgHours => avg((n) => n.hours);
  double get avgDeep => avg((n) => n.deepPct);
  double get avgRem => avg((n) => n.remPct);
  double get avgAwakenings => avg((n) => n.awakenings);
  double get avgHeart => avg((n) => n.heartRate);
  double get avgResp => avg((n) => n.respiration);
  double get avgRdi => avg((n) => n.rdi);
  double get avgEfficiency => avg((n) => n.efficiency);
  double get avgSnore => avg((n) => n.snoreMin);
  double get scoreDelta => weekDelta((n) => n.score);

  PatientNight? get lastNight => nights.isEmpty ? null : nights.first;

  /// Share of the last 14 nights that were recorded.
  double get adherence => consented ? withinDays(14).length / 14 : 0;

  /// Last 14 nights' scores, oldest first, ready for charts.
  List<double> get scoreSeries => withinDays(14).reversed.map((n) => n.score.toDouble()).toList();

  int get flaggedCount => nights.where((n) => n.note != null).length;

  /// Standard deviation of lights-out time over [days], in minutes.
  double bedtimeSpread([int days = 14]) {
    final list = withinDays(days);
    if (list.length < 2) return 0;
    final mean = avgOf(list, (n) => n.bedMin);
    final v = list.fold<double>(0, (a, n) => a + (n.bedMin - mean) * (n.bedMin - mean)) / list.length;
    return math.sqrt(v);
  }

  /// Hours below the sleep goal, summed over the last [days] nights.
  double sleepDebt([int days = 14]) =>
      withinDays(days).fold<double>(0, (a, n) => a + math.max(0.0, goalHours - n.hours));

  /// How nightly measures move together over the last 30 nights, strongest first.
  late final List<Correlation> correlations = _correlations();

  List<Correlation> _correlations() {
    final ns = withinDays(30);
    if (ns.length < 6) return const [];
    List<double> v(num Function(PatientNight) f) => [for (final n in ns) f(n).toDouble()];
    final score = v((n) => n.score);
    final list = <Correlation>[
      Correlation(
        title: 'Snoring ↔ breathing disturbances',
        r: pearson(v((n) => n.snoreMin), v((n) => n.rdi)),
        xs: v((n) => n.snoreMin),
        ys: v((n) => n.rdi),
        cause: 'More snoring',
        upText: 'more breathing disturbances',
        downText: 'fewer breathing disturbances',
      ),
      Correlation(
        title: 'Bedtime ↔ sleep score',
        r: pearson(v((n) => n.bedMin), score),
        xs: v((n) => n.bedMin),
        ys: score,
        cause: 'A later bedtime',
        upText: 'a higher sleep score',
        downText: 'a lower sleep score',
      ),
      Correlation(
        title: 'Restlessness ↔ sleep score',
        r: pearson(v((n) => n.movement), score),
        xs: v((n) => n.movement),
        ys: score,
        cause: 'More movement',
        upText: 'a higher sleep score',
        downText: 'a lower sleep score',
      ),
      Correlation(
        title: 'Room temperature ↔ sleep score',
        r: pearson(v((n) => n.roomTemp), score),
        xs: v((n) => n.roomTemp),
        ys: score,
        cause: 'A warmer bedroom',
        upText: 'a higher sleep score',
        downText: 'a lower sleep score',
      ),
      Correlation(
        title: 'Bedroom eCO₂ ↔ sleep score',
        r: pearson(v((n) => n.co2), score),
        xs: v((n) => n.co2),
        ys: score,
        cause: 'Stuffier air',
        upText: 'a higher sleep score',
        downText: 'a lower sleep score',
      ),
      Correlation(
        title: 'Heart rate ↔ sleep score',
        r: pearson(v((n) => n.heartRate), score),
        xs: v((n) => n.heartRate),
        ys: score,
        cause: 'A higher night-time heart rate',
        upText: 'a higher sleep score',
        downText: 'a lower sleep score',
      ),
    ];
    list.sort((a, b) => b.r.abs().compareTo(a.r.abs()));
    return list;
  }

  // ── Alerts, risk and findings

  /// Alerts generated from the last 7 nights with the standard thresholds.
  late final List<DoctorAlert> alerts = List.unmodifiable(_alertsWith(const AlertThresholds()));

  /// Alerts generated from the last 7 nights with custom thresholds.
  List<DoctorAlert> alertsWith(AlertThresholds t) => t.isDefault ? alerts : _alertsWith(t);

  List<DoctorAlert> _alertsWith(AlertThresholds t) {
    if (!consented) return const [];
    final out = <DoctorAlert>[];
    void add(PatientNight n, String key, AlertLevel level, IconData icon, String title, String detail) {
      out.add(DoctorAlert(
        id: '$id-${n.date.month}-${n.date.day}-$key',
        patient: this,
        level: level,
        icon: icon,
        title: title,
        detail: detail,
        date: n.date,
      ));
    }

    for (final n in withinDays(7)) {
      if (n.rdi >= t.rdiCritical) {
        add(n, 'rdi', AlertLevel.critical, Icons.air_rounded, 'Severe breathing disturbances',
            '${n.rdi.toStringAsFixed(1)} events/h (est.) · breathing ${n.respiration}/min');
      } else if (n.rdi >= t.rdiWarn) {
        add(n, 'rdi', AlertLevel.warning, Icons.air_rounded, 'Breathing disturbances',
            '${n.rdi.toStringAsFixed(1)} events/h (est.) · ${rdiBand(n.rdi).toLowerCase()} range');
      }
      if (n.hrMax >= t.hrSpike) {
        add(n, 'hr', AlertLevel.warning, Icons.monitor_heart_rounded, 'Heart-rate spike',
            'Peak ${n.hrMax} bpm during sleep · average ${n.heartRate} bpm');
      }
      if (n.hours < t.shortSleep) {
        add(n, 'short', AlertLevel.warning, Icons.timelapse_rounded, 'Very short sleep',
            '${n.hours} h asleep · ${n.bedtime} → ${n.wake}');
      }
      if (n.coughEvents >= t.cough) {
        add(n, 'cough', AlertLevel.info, Icons.sick_rounded, 'Frequent coughing',
            '${n.coughEvents} cough episodes recorded');
      }
      if (n.bedExits >= t.bedExits) {
        add(n, 'exits', AlertLevel.info, Icons.directions_walk_rounded, 'Restless night',
            '${n.bedExits} bed exits · ${n.awakenings} awakenings');
      }
    }
    if (lastSyncHours >= 36) {
      out.add(DoctorAlert(
        id: '$id-sync',
        patient: this,
        level: AlertLevel.warning,
        icon: Icons.cloud_off_rounded,
        title: 'No recent data',
        detail: 'Mattress last synced ${lastSyncHours ~/ 24} days ago',
        date: _today(),
      ));
    }
    return out;
  }

  /// 0–100. Combines last week's sleep score, breathing disturbances, alerts,
  /// a falling trend and missing nights.
  late final int riskScore = _riskScore();

  int _riskScore() {
    if (!consented || nights.isEmpty) return 0;
    final week = thisWeek.isEmpty ? nights.take(7).toList() : thisWeek;
    var r = (100 - avgOf(week, (n) => n.score)) * 0.6;
    r += math.max(0.0, avgOf(week, (n) => n.rdi) - 5) * 1.4;
    for (final a in alerts) {
      r += a.level == AlertLevel.critical
          ? 9
          : a.level == AlertLevel.warning
              ? 4
              : 1;
    }
    final d = scoreDelta;
    if (d < -2) r += -d;
    r += (1 - adherence) * 15;
    return r.clamp(0, 100).round();
  }

  RiskLevel get risk {
    final s = riskScore;
    if (s >= 45) return RiskLevel.high;
    if (s >= 25) return RiskLevel.moderate;
    return RiskLevel.low;
  }

  /// Plain-language summary generated from the last 14 nights.
  late final List<ClinicalFinding> findings = _findings();

  List<ClinicalFinding> _findings() {
    if (!consented || nights.isEmpty) return const [];
    final out = <ClinicalFinding>[];
    final w = withinDays(14);
    if (w.isEmpty) {
      return const [
        ClinicalFinding('No data in the last 14 nights', 'Ask the patient to check the mattress connection.',
            AppColors.amber, Icons.cloud_off_rounded),
      ];
    }

    final rdi = avgOf(w, (n) => n.rdi);
    if (rdi >= 15) {
      out.add(ClinicalFinding(
        'Breathing disturbances in the ${rdiBand(rdi).toLowerCase()} range',
        'Average ${rdi.toStringAsFixed(1)} events/h over ${w.length} nights. Consider a diagnostic sleep study.',
        rdiColor(rdi),
        Icons.air_rounded,
      ));
    } else if (rdi >= 5) {
      out.add(ClinicalFinding(
        'Mild breathing disturbances',
        'Average ${rdi.toStringAsFixed(1)} events/h. Keep monitoring.',
        AppColors.sky,
        Icons.air_rounded,
      ));
    }

    final short = w.where((n) => n.hours < goalHours - 1).length;
    if (short >= 3) {
      out.add(ClinicalFinding(
        'Short sleep on $short of ${w.length} nights',
        'Average ${avgOf(w, (n) => n.hours).toStringAsFixed(1)} h against a ${goalHours.toStringAsFixed(0)} h goal.',
        AppColors.amber,
        Icons.timelapse_rounded,
      ));
    }

    final spread = bedtimeSpread();
    if (spread >= 40) {
      out.add(ClinicalFinding(
        'Irregular sleep schedule',
        'Lights-out varies by ±${spread.round()} min. A fixed bedtime usually helps.',
        AppColors.amber,
        Icons.schedule_rounded,
      ));
    }

    final eff = avgOf(w, (n) => n.efficiency);
    if (eff < 85) {
      out.add(ClinicalFinding(
        'Low sleep efficiency',
        '${eff.round()}% of time in bed is spent asleep (target 85% or more).',
        AppColors.amber,
        Icons.hourglass_bottom_rounded,
      ));
    }

    final lat = avgOf(w, (n) => n.latencyMin);
    if (lat > 30) {
      out.add(ClinicalFinding(
        'Long time to fall asleep',
        'About ${lat.round()} min on average (normal is under 30 min).',
        AppColors.lavender,
        Icons.bedtime_rounded,
      ));
    }

    final hrUp = weekDelta((n) => n.heartRate);
    if (hrUp >= 3) {
      out.add(ClinicalFinding(
        'Resting heart rate rising',
        'Up ${hrUp.toStringAsFixed(1)} bpm compared with the previous week.',
        AppColors.coral,
        Icons.monitor_heart_rounded,
      ));
    }

    final spikes = w.where((n) => n.hrMax >= 115).length;
    if (spikes >= 2) {
      out.add(ClinicalFinding(
        'Repeated heart-rate spikes',
        'Peaks of 115 bpm or more on $spikes nights. Check blood pressure control.',
        AppColors.coral,
        Icons.monitor_heart_rounded,
      ));
    }

    final snore = avgOf(w, (n) => n.snoreMin);
    if (snore >= 45) {
      out.add(ClinicalFinding(
        'Heavy snoring',
        'About ${snore.round()} min of snoring per night.',
        AppColors.lilac,
        Icons.graphic_eq_rounded,
      ));
    }

    final cough = avgOf(w, (n) => n.coughEvents);
    if (cough >= 5) {
      out.add(ClinicalFinding(
        'Night-time coughing',
        '${cough.toStringAsFixed(1)} cough episodes per night on average.',
        AppColors.lilac,
        Icons.sick_rounded,
      ));
    }

    final co2 = avgOf(w, (n) => n.co2);
    if (co2 >= 1000) {
      out.add(ClinicalFinding(
        'Poor bedroom ventilation',
        'eCO₂ averages ${co2.round()} ppm. Advise airing the room before bed.',
        AppColors.mint,
        Icons.home_rounded,
      ));
    }

    if (adherence < 0.8) {
      out.add(ClinicalFinding(
        'Missing nights',
        'Only ${(adherence * 14).round()} of the last 14 nights were recorded.',
        AppColors.textMid,
        Icons.cloud_off_rounded,
      ));
    }

    final d = scoreDelta;
    if (d >= 3) {
      out.add(ClinicalFinding(
        'Sleep is improving',
        'Sleep score up ${d.toStringAsFixed(1)} points this week.',
        AppColors.mint,
        Icons.trending_up_rounded,
      ));
    } else if (d <= -3) {
      out.add(ClinicalFinding(
        'Sleep is getting worse',
        'Sleep score down ${(-d).toStringAsFixed(1)} points this week.',
        AppColors.coral,
        Icons.trending_down_rounded,
      ));
    }

    if (out.isEmpty) {
      out.add(const ClinicalFinding(
        'No concerns found',
        'All tracked measures are within the expected range.',
        AppColors.mint,
        Icons.verified_rounded,
      ));
    }
    return out;
  }
}

// ───────────────────────── Demo data ─────────────────────────

/// How a demo patient's nights are generated.
class _NightProfile {
  const _NightProfile({
    required this.score,
    required this.hours,
    required this.hr,
    required this.resp,
    this.rdi = 2,
    this.snore = 10,
    this.cough = 1,
    this.latency = 14,
    this.efficiency = 90,
    this.bedtime = 300,
    this.jitter = 30,
    this.flagEvery = 0,
    this.flagNote,
    this.gap = 0,
    this.slope = 0,
    this.temp = 22,
    this.co2 = 700,
    this.exits = 0,
    this.spike = 0,
    this.skipRecent = 0,
  });

  final int score;
  final double hours;
  final int hr;
  final int resp;
  final double rdi;
  final int snore;
  final int cough;
  final int latency;
  final int efficiency;
  final int bedtime; // minutes after 18:00
  final int jitter; // ± minutes
  final int flagEvery; // every n-th night is a bad, flagged night (0 = never)
  final String? flagNote;
  final double gap; // chance a night is missing
  final double slope; // score change per night going back in time
  final double temp;
  final int co2;
  final int exits;
  final int spike; // extra heart-rate peak on bad nights
  final int skipRecent; // most recent nights with no data
}

/// Static demo data (front-end only). Replace with API calls later.
class DoctorData {
  DoctorData._();

  static DateTime _inDays(int days, int hour, int minute) {
    final t = dayAgo(-days);
    return DateTime(t.year, t.month, t.day, hour, minute);
  }

  static DateTime _ago(int days) => dayAgo(days);

  static final List<DoctorPatient> patients = [
    DoctorPatient(
      id: 'omar',
      name: 'Omar Hassan',
      age: 58,
      sex: 'Male',
      condition: 'Sleep apnea follow-up',
      modeId: 'elderly',
      consented: true,
      mrn: 'NV-10388',
      phone: '+20 100 482 1190',
      heightCm: 176,
      weightKg: 98,
      diagnoses: const ['Suspected obstructive sleep apnea', 'Hypertension'],
      medications: const ['Amlodipine 5 mg, once daily'],
      consentScopes: const ['Sleep reports', 'Vitals', 'Sound events', 'Alerts'],
      sharedSince: _ago(94),
      nextVisit: _inDays(0, 14, 0),
      lastSyncHours: 6,
      nights: _gen(23, const _NightProfile(
        score: 64, hours: 6.2, hr: 67, resp: 17, rdi: 14, snore: 70, latency: 12, efficiency: 84,
        bedtime: 320, flagEvery: 3, flagNote: 'Irregular breathing pattern flagged by the Guardian',
        slope: 0.25, exits: 1, co2: 900,
      )),
    ),
    DoctorPatient(
      id: 'sara',
      name: 'Sara Ahmed',
      age: 34,
      sex: 'Female',
      condition: 'Asthma monitoring',
      modeId: 'standard',
      consented: true,
      mrn: 'NV-10421',
      phone: '+20 111 230 7745',
      heightCm: 164,
      weightKg: 58,
      diagnoses: const ['Asthma, mild persistent'],
      medications: const ['Budesonide/formoterol inhaler, twice daily', 'Salbutamol inhaler as needed'],
      allergies: const ['Dust mites'],
      consentScopes: const ['Sleep reports', 'Vitals', 'Sound events', 'Alerts'],
      sharedSince: _ago(120),
      nextVisit: _inDays(2, 10, 30),
      lastSyncHours: 7,
      nights: _gen(11, const _NightProfile(
        score: 83, hours: 7.4, hr: 61, resp: 15, rdi: 3, snore: 8, cough: 4, latency: 15, efficiency: 90,
        bedtime: 290, jitter: 25, flagEvery: 5, flagNote: 'Coughing cluster flagged by the Guardian',
      )),
    ),
    DoctorPatient(
      id: 'lina',
      name: 'Lina Mostafa',
      age: 21,
      sex: 'Female',
      condition: 'Insomnia',
      modeId: 'student',
      consented: true,
      mrn: 'NV-10502',
      phone: '+20 122 908 3314',
      heightCm: 160,
      weightKg: 52,
      diagnoses: const ['Chronic insomnia disorder'],
      medications: const ['Melatonin 2 mg, as needed'],
      allergies: const ['Penicillin'],
      consentScopes: const ['Sleep reports', 'Vitals', 'Alerts'],
      sharedSince: _ago(41),
      nextVisit: _inDays(6, 12, 0),
      lastSyncHours: 9,
      nights: _gen(35, const _NightProfile(
        score: 70, hours: 6.4, hr: 64, resp: 15, rdi: 2, snore: 3, latency: 42, efficiency: 80,
        bedtime: 360, jitter: 55, slope: -0.2, co2: 1100,
      )),
    ),
    DoctorPatient(
      id: 'youssef',
      name: 'Youssef Adel',
      age: 27,
      sex: 'Male',
      condition: 'Training recovery',
      modeId: 'athlete',
      consented: true,
      mrn: 'NV-10533',
      phone: '+20 106 771 2058',
      heightCm: 182,
      weightKg: 78,
      diagnoses: const ['Healthy · sports medicine follow-up'],
      consentScopes: const ['Sleep reports', 'Vitals'],
      sharedSince: _ago(63),
      lastSyncHours: 5,
      nights: _gen(47, const _NightProfile(
        score: 87, hours: 8.0, hr: 52, resp: 13, rdi: 1.5, snore: 4, latency: 9, efficiency: 94,
        bedtime: 270, jitter: 20,
      )),
    ),
    DoctorPatient(
      id: 'nadia',
      name: 'Nadia Farouk',
      age: 45,
      sex: 'Female',
      condition: 'Shift-work fatigue',
      modeId: 'shift',
      consented: true,
      mrn: 'NV-10467',
      phone: '+20 109 554 8821',
      heightCm: 168,
      weightKg: 70,
      diagnoses: const ['Shift work sleep disorder', 'Iron-deficiency anaemia'],
      medications: const ['Ferrous sulfate 325 mg, once daily'],
      consentScopes: const ['Sleep reports', 'Vitals', 'Alerts'],
      sharedSince: _ago(77),
      nextVisit: _inDays(3, 9, 0),
      lastSyncHours: 11,
      nights: _gen(59, const _NightProfile(
        score: 61, hours: 5.7, hr: 68, resp: 16, rdi: 6, snore: 15, latency: 20, efficiency: 85,
        bedtime: 420, jitter: 110, flagEvery: 4, flagNote: 'Very short sleep after a night shift',
      )),
    ),
    DoctorPatient(
      id: 'mariam',
      name: 'Mariam Saleh',
      age: 39,
      sex: 'Female',
      condition: 'Hypertension · night-time heart rate',
      modeId: 'standard',
      consented: true,
      mrn: 'NV-10549',
      phone: '+20 115 302 6670',
      heightCm: 162,
      weightKg: 74,
      diagnoses: const ['Essential hypertension'],
      medications: const ['Losartan 50 mg, once daily'],
      allergies: const ['Ibuprofen'],
      consentScopes: const ['Sleep reports', 'Vitals', 'Alerts'],
      sharedSince: _ago(28),
      nextVisit: _inDays(9, 11, 15),
      lastSyncHours: 50,
      nights: _gen(71, const _NightProfile(
        score: 74, hours: 6.9, hr: 72, resp: 15, rdi: 4, snore: 20, latency: 18, efficiency: 88,
        bedtime: 300, flagEvery: 4, spike: 16, flagNote: 'Heart-rate spike flagged by the Guardian',
        skipRecent: 2,
      )),
    ),
    DoctorPatient(
      id: 'hany',
      name: 'Hany Tawfik',
      age: 71,
      sex: 'Male',
      condition: 'COPD · night breathing',
      modeId: 'elderly',
      consented: true,
      mrn: 'NV-10311',
      phone: '+20 100 117 4432',
      heightCm: 170,
      weightKg: 66,
      diagnoses: const ['COPD, GOLD 2', 'Benign prostatic hyperplasia'],
      medications: const ['Tiotropium inhaler, once daily', 'Salbutamol inhaler as needed', 'Tamsulosin 0.4 mg'],
      consentScopes: const ['Sleep reports', 'Vitals', 'Sound events', 'Alerts'],
      sharedSince: _ago(150),
      nextVisit: _inDays(1, 16, 30),
      lastSyncHours: 8,
      nights: _gen(83, const _NightProfile(
        score: 66, hours: 6.5, hr: 70, resp: 19, rdi: 9, snore: 35, cough: 5, latency: 16, efficiency: 83,
        bedtime: 250, flagEvery: 4, exits: 2, temp: 24.5, gap: 0.15,
        flagNote: 'Restless night with frequent bed exits',
      )),
    ),
    DoctorPatient(
      id: 'karim',
      name: 'Karim Nabil',
      age: 63,
      sex: 'Male',
      condition: 'Waiting for consent',
      modeId: 'elderly',
      consented: false,
      invitedDaysAgo: 3,
      nights: const [],
    ),
    DoctorPatient(
      id: 'dina',
      name: 'Dina Ezz',
      age: 52,
      sex: 'Female',
      condition: 'Waiting for consent',
      modeId: 'standard',
      consented: false,
      invitedDaysAgo: 9,
      nights: const [],
    ),
  ];

  static DoctorPatient? byId(String id) {
    for (final p in patients) {
      if (p.id == id) return p;
    }
    return null;
  }

  static final Map<String, List<ClinicalNote>> seedNotes = {
    'omar': [
      ClinicalNote(
        date: _ago(12),
        tag: 'Plan',
        text: 'Discussed weight loss and side-sleeping. Review the breathing index in 2 weeks and refer for '
            'polysomnography if it stays above 15/h.',
      ),
      ClinicalNote(
        date: _ago(31),
        text: 'Wife reports loud snoring and pauses in breathing. Morning headaches 2–3 times a week.',
      ),
    ],
    'sara': [
      ClinicalNote(
        date: _ago(20),
        tag: 'Medication',
        text: 'Stepped up to budesonide/formoterol twice daily. Watch night-time cough on the mattress data.',
      ),
    ],
    'lina': [
      ClinicalNote(
        date: _ago(9),
        tag: 'Plan',
        text: 'Started CBT-I: fixed wake time 07:30, no screens after 23:00, bed only for sleep.',
      ),
    ],
    'nadia': [
      ClinicalNote(
        date: _ago(15),
        text: 'Rotating night shifts 3×/week. Advised anchor sleep 09:00–13:00 after nights and blackout curtains.',
      ),
    ],
    'hany': [
      ClinicalNote(
        date: _ago(6),
        tag: 'Follow-up',
        text: 'Daughter reports he gets up 3–4 times a night. Check nocturia and inhaler technique at next visit.',
      ),
    ],
  };

  static const Map<String, List<CareTask>> seedPlans = {
    'omar': [
      CareTask('Refer for overnight sleep study'),
      CareTask('Repeat blood pressure check', done: true),
      CareTask('Weight-loss counselling'),
    ],
    'sara': [
      CareTask('Review inhaler technique', done: true),
      CareTask('Peak-flow diary for 2 weeks'),
    ],
    'lina': [
      CareTask('CBT-I session 2 of 6'),
      CareTask('Sleep diary review'),
    ],
    'nadia': [
      CareTask('Repeat ferritin test'),
      CareTask('Letter to employer about shift pattern'),
    ],
    'mariam': [
      CareTask('Home blood pressure log'),
      CareTask('Ask patient to reconnect mattress'),
    ],
    'hany': [
      CareTask('Spirometry review'),
      CareTask('Urology referral for nocturia'),
    ],
  };

  static List<PatientNight> _gen(int seed, _NightProfile p) {
    final r = math.Random(seed);
    int jit(int range) => r.nextInt(range * 2 + 1) - range;
    final out = <PatientNight>[];
    for (var i = 0; i < 30; i++) {
      final skip = i < p.skipRecent || (i > 0 && r.nextDouble() < p.gap);
      if (skip) continue;
      final bad = p.flagEvery > 0 && i % p.flagEvery == 1;

      final score = (p.score + jit(7) - (bad ? 15 : 0) + p.slope * i).round().clamp(30, 98).toInt();
      final eff = (p.efficiency + jit(4) - (bad ? 6 : 0)).clamp(62, 98).toInt();
      final hours = (p.hours + (r.nextDouble() - 0.5) * 1.4 - (bad ? 0.9 : 0.0)).clamp(3.8, 9.8).toDouble();
      final latency = (p.latency + jit(8) + (bad ? 12 : 0)).clamp(3, 90).toInt();
      final inBed = (hours * 60 * 100 / eff).round();
      final awake = (100 - eff).clamp(2, 30).toInt();
      final deep = 14 + r.nextInt(9) - (score < 60 ? 4 : 0);
      final rem = 18 + r.nextInt(8);
      final hr = p.hr + jit(2) + (bad ? 4 : 0);
      final rdi = math.max(0.0, p.rdi * (0.75 + r.nextDouble() * 0.5) + (bad ? p.rdi * 0.8 + 6 : 0.0));

      out.add(PatientNight(
        date: dayAgo(i),
        score: score,
        hours: double.parse(hours.toStringAsFixed(1)),
        bedMin: p.bedtime + jit(p.jitter),
        inBedMin: inBed,
        latencyMin: latency,
        efficiency: eff,
        deepPct: deep,
        remPct: rem,
        awakePct: awake,
        awakenings: (score >= 80 ? r.nextInt(2) : 1 + r.nextInt(4)) + (bad ? 2 : 0),
        bedExits: r.nextInt(2) + p.exits + (bad ? 2 : 0),
        heartRate: hr,
        hrMin: hr - 6 - r.nextInt(5),
        hrMax: hr + 14 + r.nextInt(10) + (bad ? 6 + p.spike : 0),
        respiration: p.resp + jit(1) + (bad ? 2 : 0),
        rdi: double.parse(rdi.toStringAsFixed(1)),
        movement: (20 + r.nextInt(25) + (bad ? 15 : 0)).clamp(0, 100).toInt(),
        snoreMin: math.max(0, p.snore + jit(12) + (bad ? 25 : 0)),
        coughEvents: math.max(0, p.cough + jit(1) + (bad ? 4 : 0)),
        roomTemp: double.parse((p.temp + (r.nextDouble() - 0.5) * 1.6).toStringAsFixed(1)),
        humidity: 42 + r.nextInt(18),
        co2: math.max(400, p.co2 + jit(180)),
        seed: seed * 100 + i,
        note: bad ? p.flagNote : null,
      ));
    }
    return out;
  }
}
