import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../models/guardian.dart';
import '../models/sleep_mode.dart';
import '../models/sleep_night.dart';
import '../theme/app_colors.dart';

/// Deterministic demo data used until the Express.js / FastAPI backend is ready.
class MockRepository {
  MockRepository._();

  // ───────────────────────── Sleep history ─────────────────────────

  /// Index 0 = last night, 1 = the night before, …
  static List<SleepNight> nights(int count) =>
      List.generate(count, (i) => _night(i), growable: false);

  /// DEMO ONLY: the other side of the mattress in Couple mode, until the
  /// backend returns per-side data from the 12 pressure channels (MR20).
  static List<SleepNight> partnerNights(int count) =>
      List.generate(count, (i) => _night(i, seed: 101), growable: false);

  /// DEMO ONLY: a child's nights on their own child-sized topper (Baby &
  /// Parent, MR27/MR28), until a child device can be paired.
  static List<SleepNight> childNights(int count) =>
      List.generate(count, (i) => _night(i, seed: 202, bedHour: 19, inBedBase: 560), growable: false);

  /// DEMO ONLY: a dependent's nights for the Caretaker summary, keyed by a
  /// stable number per linked person.
  static List<SleepNight> dependentNights(int count, int personSeed) =>
      List.generate(count, (i) => _night(i, seed: 300 + personSeed), growable: false);

  static SleepNight _night(int i, {int seed = 0, int bedHour = 22, int inBedBase = 400}) {
    final r = math.Random(i * 31 + 7 + seed * 1009);
    final today = DateTime.now();
    final morning = DateTime(today.year, today.month, today.day).subtract(Duration(days: i));
    final bedtime = morning
        .subtract(const Duration(days: 1))
        .add(Duration(hours: bedHour, minutes: 15 + r.nextInt(95)));
    final inBed = inBedBase + r.nextInt(110);

    // Estimated stages in ~90 min cycles (ADXL355 movement + heart rate).
    final stages = <StageSegment>[];
    double t = 0;
    final latency = 6.0 + r.nextInt(16);
    stages.add(StageSegment(SleepStage.awake, 0, latency));
    t += latency;
    var cycle = 0;
    while (t < inBed - 5) {
      final lateness = cycle / 5;
      final seq = <(SleepStage, double)>[
        (SleepStage.light, 18.0 + r.nextInt(16)),
        (SleepStage.deep, math.max(6.0, 34 - 22 * lateness + r.nextInt(10))),
        (SleepStage.light, 10.0 + r.nextInt(12)),
        (SleepStage.rem, 10 + 18 * lateness + r.nextInt(8)),
        if (r.nextDouble() < 0.35) (SleepStage.awake, 2.0 + r.nextInt(7)),
      ];
      for (final (stage, d) in seq) {
        if (t >= inBed) break;
        final dur = math.min(d, inBed - t);
        stages.add(StageSegment(stage, t, dur));
        t += dur;
      }
      cycle++;
    }

    final points = (inBed / 10).ceil();
    List<double> series(double Function(double p) f) => List<double>.generate(points, (k) => f(k / points));

    final baseHr = 58.0 + r.nextInt(6);
    final hr = series((p) => baseHr + 6 * math.cos(p * math.pi * 1.6) + r.nextDouble() * 3 + (r.nextDouble() < 0.06 ? 8 : 0));
    final resp = series((p) => 14.5 + 1.2 * math.cos(p * math.pi * 2) + r.nextDouble() * 1.1);
    final move = series((p) => r.nextDouble() < 0.12 ? 0.45 + r.nextDouble() * 0.5 : r.nextDouble() * 0.2);
    final sound = series((p) => 32 + r.nextDouble() * 6 + (math.sin(p * 18) > 0.7 ? 12 + r.nextDouble() * 6 : 0));
    final baseT = 21.0 + r.nextDouble() * 2.5;
    final temp = series((p) => baseT + 0.8 * math.cos(p * math.pi) + r.nextDouble() * 0.2);
    final baseH = 42.0 + r.nextDouble() * 10;
    final hum = series((p) => baseH + 4 * math.sin(p * math.pi) + r.nextDouble());
    final tvoc = series((p) => 110 + 160 * p + r.nextDouble() * 40);
    final eco2 = series((p) => 520 + 420 * p + r.nextDouble() * 50);

    final awake = stages.where((s) => s.stage == SleepStage.awake).fold(0.0, (a, s) => a + s.durationMin);
    final eff = (inBed - awake) / inBed;
    final score = (35 + eff * 45 + (inBed / 60 - 6.5) * 6 + r.nextInt(12)).clamp(48, 97).round();

    return SleepNight(
      date: morning,
      score: score,
      timeInBedMin: inBed,
      bedtime: bedtime,
      stages: stages,
      heartRate: hr,
      respiration: resp,
      movement: move,
      soundDb: sound,
      temperature: temp,
      humidity: hum,
      tvoc: tvoc,
      eco2: eco2,
      snoreEvents: 4 + r.nextInt(30),
      coughEvents: r.nextInt(6),
      bedExits: r.nextInt(3),
      avgLoadKg: 52 + r.nextDouble() * 6,
    );
  }

  // ───────────────────────── Modes ─────────────────────────

  static const modes = <SleepMode>[
    SleepMode(
      id: 'standard',
      name: 'Standard',
      tagline: 'Balanced, everyday sleep tracking',
      description: 'The default NUVIA experience: live vitals, nightly reports and gentle guidance for healthy sleep.',
      icon: Icons.nights_stay_rounded,
      colors: [AppColors.violet, AppColors.sky],
      features: ['Full live dashboard', 'Nightly sleep score', 'Weekly sleep balance and debt', 'Your best bedtime from history'],
      settings: ['Morning report', 'Bedtime reminder'],
      defaultGoalHours: 8,
      spotlightTitle: 'Standard mode',
      spotlightBody: 'Tonight\'s goal is 8 hours. Wind down starts at 22:45.',
      metricLabel: 'Goal',
      metricValue: '8h',
    ),
    SleepMode(
      id: 'student',
      name: 'Student',
      tagline: 'Protect sleep around study & exams',
      description: 'Enter your exam and deadline dates. NUVIA tracks how regular your sleep is in study periods, flags short or skipped nights before exams and relates late screens and caffeine to your sleep.',
      icon: Icons.school_rounded,
      colors: [Color(0xFF8B5CF6), Color(0xFFEC4899)],
      features: ['Exam & deadline dates with countdown', 'Bedtime and wake-time regularity', 'Short-night flags before exams', 'Screens & caffeine vs sleep quality'],
      settings: ['Exam week boost', 'Screen-time reminder', 'Nap suggestions'],
      defaultGoalHours: 7.5,
      spotlightTitle: 'Exam in 2 days',
      spotlightBody: 'Sleep before 23:30 tonight to protect memory consolidation.',
      metricLabel: 'Balance',
      metricValue: '72%',
    ),
    SleepMode(
      id: 'athlete',
      name: 'Athlete',
      tagline: 'Recovery-first sleep insights',
      description: 'Log your training sessions. Each night NUVIA estimates your recovery from sleep duration, restlessness, breathing rate and heart-rate trend against your own baseline, and relates training load to the next night.',
      icon: Icons.directions_run_rounded,
      colors: [Color(0xFFF97316), Color(0xFFFACC15)],
      features: ['Training log (type, duration, intensity)', 'Nightly recovery estimate', 'Training load vs next night', 'Extra-sleep or lighter-training suggestions'],
      settings: ['Post-workout wind down', 'Recovery alerts'],
      defaultGoalHours: 9,
      spotlightTitle: 'Recovery estimate',
      spotlightBody: 'Resting heart rate dropped 3 bpm overnight. A good day for a hard session.',
      metricLabel: 'Recovery',
      metricValue: '82',
    ),
    SleepMode(
      id: 'shift',
      name: 'Shift Worker',
      tagline: 'Built for irregular schedules',
      description: 'Enter day, evening, night or rotating shifts. Sleep is tracked at any time of day, each shift type keeps its own baseline, and NUVIA recommends sleep windows that fit your next shifts.',
      icon: Icons.schedule_rounded,
      colors: [Color(0xFF0EA5E9), Color(0xFF6366F1)],
      features: ['Shift rota (day, evening, night, rotating)', 'Daytime sleep and naps', 'Separate baselines per shift type', 'Sleep windows for upcoming shifts'],
      settings: ['Blackout reminder', 'Pre-shift nap'],
      defaultGoalHours: 7,
      spotlightTitle: 'Day sleep window',
      spotlightBody: 'Your next window is 08:30–15:30. Blackout curtains on, phone on silent.',
      metricLabel: 'Window',
      metricValue: '7h',
    ),
    SleepMode(
      id: 'travel',
      name: 'Travel & Jet Lag',
      tagline: 'Shift your clock gently',
      description: 'Enter your trip dates and destination time zone. NUVIA plans gradual bedtime shifts before departure and after return, tracks how you get back to your baseline, and keeps travel nights out of it.',
      icon: Icons.flight_takeoff_rounded,
      colors: [Color(0xFF14B8A6), Color(0xFF3B82F6)],
      features: ['Trip dates and time zones', 'Gradual before/after plan', 'Adjustment progress after return', 'Travel nights left out of the baseline'],
      settings: ['Auto-detect time zone', 'Daily shift reminder'],
      defaultGoalHours: 8,
      spotlightTitle: 'Adapting to Tokyo',
      spotlightBody: 'Day 2 of 5 — go to bed 30 minutes earlier tonight.',
      metricLabel: 'Shift',
      metricValue: '−30m',
    ),
    SleepMode(
      id: 'couple',
      name: 'Couple',
      tagline: 'Two sleepers, two reports',
      description: 'Two sleepers on one mattress, each with their own profile and their own side. NUVIA relates one partner\'s movement and snoring to the other\'s wake-ups, and each person\'s data stays private unless they share it.',
      icon: Icons.favorite_rounded,
      colors: [Color(0xFFF43F5E), Color(0xFFA855F7)],
      features: ['Two profiles on one mattress', 'Separate results per side', 'Partner disturbance insights', 'Private unless shared'],
      settings: ['Partner disturbance insights'],
      defaultGoalHours: 8,
      spotlightTitle: 'Both sides tracked',
      spotlightBody: 'Left: you · 64 bpm   Right: partner · 58 bpm',
      metricLabel: 'Sides',
      metricValue: '2',
    ),
    SleepMode(
      id: 'elderly',
      name: 'Elderly',
      tagline: 'Larger text, bed-exit awareness',
      description: 'Larger text, bed exits and returns with their duration, a caregiver notice when you do not return in time, and flags for unusual night-time activity — only during the hours you choose.',
      icon: Icons.elderly_rounded,
      colors: [Color(0xFF22C55E), Color(0xFF14B8A6)],
      features: ['Bed exits with duration', 'Caregiver notice if not back in time', 'Unusual night activity vs baseline', 'Notification hours'],
      settings: ['Notify family on long bed exit', 'Large text'],
      defaultGoalHours: 7.5,
      hasDependents: true,
      spotlightTitle: 'Bed-exit monitor on',
      spotlightBody: 'Last left bed at 02:14 · returned after 7 minutes.',
      metricLabel: 'Exits',
      metricValue: '1',
    ),
    SleepMode(
      id: 'baby',
      name: 'Baby & Parent',
      tagline: 'A calm parent view',
      description: 'Follows your child\'s sleep on their own bed with a child-sized topper — never bed-sharing in an adult bed. Shows sleep duration, night wakings and bed exits, notifies you of wakings, and tracks your own disruption. Not a medical or infant safety device.',
      icon: Icons.child_care_rounded,
      colors: [Color(0xFFFDA4AF), Color(0xFFC4B5FD)],
      features: ["Child's own bed and topper only", 'Duration, wakings and bed exits', 'Notifications of wakings and exits', "Parent's own sleep disruption"],
      settings: ['Quiet-hours alerts', 'Second-parent access'],
      defaultGoalHours: 8,
      hasDependents: true,
      spotlightTitle: 'Little one is calm',
      spotlightBody: 'Nursery 22°C · no unusual movement in the last hour.',
      metricLabel: 'Nap',
      metricValue: '1h20',
    ),
    SleepMode(
      id: 'caretaker',
      name: 'Caretaker',
      tagline: 'Look after the people you care for',
      description: 'Monitor authorised dependents with their consent. Only the data they choose to share is visible.',
      icon: Icons.volunteer_activism_rounded,
      colors: [Color(0xFF06B6D4), Color(0xFF84CC16)],
      features: ['Summary per person: occupancy, bed exits, alerts', 'Consent-based sharing', 'Choose which notifications you get', 'Never shows their vitals'],
      settings: ['Critical alerts only', 'Daily digest'],
      defaultGoalHours: 8,
      hasDependents: true,
      spotlightTitle: 'Watching 2 people',
      spotlightBody: 'Mom and Grandpa are both resting. No unusual events tonight.',
      metricLabel: 'Calm',
      metricValue: '2/2',
    ),
    SleepMode(
      id: 'doctor',
      name: 'Doctor',
      tagline: 'Follow your patients\' sleep with their consent',
      description: 'Review sleep reports and alerts for patients who chose to share them with you. You only see what they allow.',
      icon: Icons.medical_services_rounded,
      colors: [Color(0xFF14B8A6), Color(0xFF3B82F6)],
      features: ['Patient overview', 'Shared sleep reports', 'Clinical alert review'],
      settings: ['Critical alerts only', 'Weekly patient digest'],
      defaultGoalHours: 8,
      hasDependents: true,
      spotlightTitle: 'Reviewing 2 patients',
      spotlightBody: 'Both patients slept through the night. No alerts need your review.',
      metricLabel: 'Patients',
      metricValue: '2',
    ),
  ];

  // ───────────────────────── AI & Guardians ─────────────────────────

  static List<GuardianAlert> alerts() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final r = math.Random(42);
    List<double> series(double base, double peak, int s, int e, double noise) => List.generate(
          60,
          (k) => (k >= s && k <= e ? peak : base) + (r.nextDouble() - 0.5) * noise,
        );
    return [
      GuardianAlert(
        id: 'a1',
        type: AlertType.respiratory,
        severity: AlertSeverity.notice,
        title: 'Breathing rate rose above your usual range',
        summary: 'Between 03:12 and 03:26 the mattress measured an average breathing rate of 22/min. Your usual night-time range is 14–17/min.',
        time: today.add(const Duration(hours: 3, minutes: 12)),
        evidence: const [
          Evidence('Peak breathing rate', '24 /min', 'Highest one-minute estimate', sensor: 'ADXL355'),
          Evidence('Duration', '14 min', 'Time spent above your range', sensor: 'ADXL355'),
          Evidence('Body movement', 'Low', 'You were lying still', sensor: 'ADXL355'),
          Evidence('In bed', 'Yes', 'Body pressure was stable', sensor: 'FSR'),
        ],
        series: series(15, 22.5, 28, 42, 2),
        seriesUnit: '/min',
        highlightStart: 28,
        highlightEnd: 42,
        baselineLow: 14,
        baselineHigh: 17,
      ),
      GuardianAlert(
        id: 'a2',
        type: AlertType.asthma,
        severity: AlertSeverity.attention,
        title: 'Cluster of cough sounds',
        summary: '9 cough-like sounds were picked up by the microphone within 6 minutes at 01:55, together with slightly faster breathing.',
        time: today.add(const Duration(hours: 1, minutes: 55)),
        evidence: const [
          Evidence('Cough sounds', '9', 'Peaks above 62 dB', sensor: 'INMP441'),
          Evidence('Breathing rate', '19 /min', 'Above your 14–17 range', sensor: 'ADXL355'),
          Evidence('Humidity', '36 %RH', 'Drier than usual', sensor: 'SHT31'),
          Evidence('TVOC', '410 ppb', 'Air quality was moderate', sensor: 'SGP30'),
        ],
        series: series(15.5, 19, 20, 32, 2.4),
        seriesUnit: '/min',
        highlightStart: 20,
        highlightEnd: 32,
        baselineLow: 14,
        baselineHigh: 17,
      ),
      GuardianAlert(
        id: 'a3',
        type: AlertType.nightmare,
        severity: AlertSeverity.notice,
        title: 'Possible night-time distress',
        summary: 'Strong sudden movement with a heart-rate rise of +18 bpm at 04:40, during an estimated REM period.',
        time: today.subtract(const Duration(days: 1)).add(const Duration(hours: 4, minutes: 40)),
        evidence: const [
          Evidence('Heart rate', '+18 bpm', 'Rise within 40 seconds', sensor: 'ADXL355'),
          Evidence('Movement', '31 mg RMS', 'Sudden, strong motion', sensor: 'ADXL355'),
          Evidence('Load shift', 'Left → right', 'Weight moved across zones', sensor: 'FSR'),
          Evidence('Sound', '58 dB', 'Short vocal sound', sensor: 'INMP441'),
        ],
        series: series(60, 78, 34, 40, 3),
        seriesUnit: 'bpm',
        highlightStart: 34,
        highlightEnd: 40,
        baselineLow: 56,
        baselineHigh: 66,
      ),
      GuardianAlert(
        id: 'a4',
        type: AlertType.activity,
        severity: AlertSeverity.info,
        title: 'Out of bed for 11 minutes',
        summary: 'The force sensors showed an empty mattress from 02:31 to 02:42.',
        time: today.subtract(const Duration(days: 2)).add(const Duration(hours: 2, minutes: 31)),
        evidence: const [
          Evidence('Left bed', '02:31', 'Body pressure dropped below 1 mmHg', sensor: 'FSR'),
          Evidence('Returned', '02:42', 'Pressure restored', sensor: 'FSR'),
          Evidence('Usual', '0–1 / night', 'Your typical bed exits', sensor: 'FSR'),
        ],
        series: series(13.5, 0, 25, 36, 0.4), // average body pressure, mmHg
        seriesUnit: 'mmHg',
        highlightStart: 25,
        highlightEnd: 36,
        baselineLow: 12,
        baselineHigh: 15,
        reviewed: true,
      ),
    ];
  }

  /// Plain-language summary of [n], so it matches History for the same night.
  static String tonightSummary(SleepNight n) =>
      'You slept ${n.durationLabel} with a score of ${n.score}. Your heart rate from the mattress sensor settled '
      'to ${n.hrMin.round()} bpm, and the room stayed around ${n.tempAvg.round()}°C. '
      'One short breathing rise around 3 am was flagged for you to review.';

  static const insights = <Insight>[
    Insight(
      title: 'Caffeine after 4 pm',
      body: 'On days you logged coffee after 16:00, your estimated deep sleep was 18% shorter.',
      icon: Icons.local_cafe_rounded,
      color: AppColors.amber,
      tag: 'Lifestyle',
    ),
    Insight(
      title: 'Cooler room, better nights',
      body: 'Your humidity & room temperature readings show your best scores at 20–22°C. Tonight your room is around 24°C.',
      icon: Icons.thermostat_rounded,
      color: AppColors.sky,
      tag: 'Humidity & room temperature',
    ),
    Insight(
      title: 'Fresher air, calmer nights',
      body: 'When TVOC stayed under 220 ppb you had 40% fewer restless moments. Open a window before bed.',
      icon: Icons.air_rounded,
      color: AppColors.mint,
      tag: 'Asthma detected',
    ),
    Insight(
      title: 'Consistency wins',
      body: 'Your bedtime varied by 74 minutes this week. Try keeping it within 30 minutes.',
      icon: Icons.event_repeat_rounded,
      color: AppColors.lavender,
      tag: 'Routine',
    ),
  ];

  static const plan = <PlanStep>[
    PlanStep('Lights out by 23:15', 'Anchor a steady bedtime', done: true),
    PlanStep('No caffeine after 15:00', 'Protect your deep sleep', done: true),
    PlanStep('Room at 21°C', 'Cool rooms help you fall asleep faster'),
    PlanStep('10-minute wind-down breathing', 'Breathe with the sleeper on Home'),
    PlanStep('Air out the room before bed', 'Keeps TVOC and CO₂ low'),
    PlanStep('Same wake time on the weekend', 'Keeps your body clock steady'),
    PlanStep('Morning daylight for 10 minutes', 'Sets tonight\'s sleepiness'),
  ];
}
