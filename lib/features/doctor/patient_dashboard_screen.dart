import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/export/csv_export.dart';
import '../../core/export/deliver_file.dart';
import '../../core/export/pdf_reports.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/glass_card.dart';
import '../../core/widgets/motion.dart';
import '../../core/widgets/score_ring.dart';
import '../../core/widgets/starfield_background.dart';
import 'doctor_charts.dart';
import 'doctor_chat.dart';
import 'doctor_csv.dart';
import 'doctor_data.dart';
import 'doctor_state.dart';
import 'doctor_widgets.dart';

/// Clinical dashboard for one patient who shared their data with the doctor.
///
/// Identity card with risk score and quick actions, then six tabs:
/// Summary (snapshot, automated findings, alerts, last night, trend, profile) ·
/// Sleep (duration, stages, schedule, efficiency, awakenings) ·
/// Vitals (heart rate, breathing, sound, movement, bedroom) ·
/// Insights (forecast, sleep debt, correlations, alert thresholds, timeline) ·
/// Nights (night-by-night log) · Care (visit, care plan, notes, reports).
class PatientDashboardScreen extends ConsumerStatefulWidget {
  const PatientDashboardScreen({super.key, required this.patientId});
  final String patientId;

  @override
  ConsumerState<PatientDashboardScreen> createState() => _PatientDashboardScreenState();
}

class _PatientDashboardScreenState extends ConsumerState<PatientDashboardScreen> {
  static const _ranges = [7, 14, 30];

  int _tab = 0; // 0 summary · 1 sleep · 2 vitals · 3 insights · 4 nights · 5 care
  int _range = 1; // index in _ranges
  bool _flaggedOnly = false;

  void _back() => context.canPop() ? context.pop() : context.go('/doctor');

  @override
  Widget build(BuildContext context) {
    final p = DoctorData.byId(widget.patientId);
    if (p == null || !p.consented || p.nights.isEmpty) return _locked();

    final pinned = ref.watch(pinnedPatientsProvider).contains(p.id);
    final reviewed = ref.watch(reviewedAlertsProvider);
    final openAlerts = p.alertsWith(thresholdsOf(ref, p.id)).where((a) => !reviewed.contains(a.id)).toList();
    final unread = ref.watch(chatProvider)[p.id]?.unread ?? 0;
    final visit = nextVisitOf(ref, p);
    final bottom = MediaQuery.paddingOf(context).bottom;
    final days = _ranges[_range];
    final window = p.withinDays(days); // newest first
    final asc = window.reversed.toList(); // oldest first, for charts

    final content = switch (_tab) {
      0 => _summary(p, openAlerts),
      1 => _sleep(p, window, asc, days),
      2 => _vitals(window, asc, days),
      3 => _insights(p),
      4 => _nights(p),
      _ => _care(p, visit),
    };

    return StarfieldBackground(
      animate: false, // still sky keeps this data-heavy screen light
      showClouds: false,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          bottom: false,
          child: CustomScrollView(
            slivers: [
              SliverToBoxAdapter(child: _header(p, pinned, visit, openAlerts.length, unread)),
              SliverPersistentHeader(
                pinned: true,
                delegate: _PdTabsHeader(
                  child: DoctorTabs(
                    labels: const ['Summary', 'Sleep', 'Vitals', 'Insights', 'Nights', 'Care'],
                    icons: const [
                      Icons.space_dashboard_rounded,
                      Icons.bedtime_rounded,
                      Icons.monitor_heart_rounded,
                      Icons.psychology_rounded,
                      Icons.calendar_month_rounded,
                      Icons.assignment_rounded,
                    ],
                    counts: [openAlerts.length, 0, 0, 0, 0, 0],
                    index: _tab,
                    onChanged: (i) => setState(() => _tab = i),
                  ),
                ),
              ),
              SliverPadding(
                padding: EdgeInsets.fromLTRB(20, 8, 20, bottom + 28),
                sliver: SliverList(
                  delegate: SliverChildListDelegate([
                    for (var i = 0; i < content.length; i++) content[i],
                  ]),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ───────────── Header ─────────────

  Widget _header(DoctorPatient p, bool pinned, DateTime? visit, int alerts, int unread) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 6),
      child: Column(
        children: [
          Row(
            children: [
              CircleIconButton(icon: Icons.arrow_back_rounded, onTap: _back),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('PATIENT DASHBOARD', style: AppText.label.copyWith(color: AppColors.teal)),
                    Text(
                      'MRN ${p.mrn} · ${syncAgo(p.lastSyncHours)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.body(11.5, color: p.lastSyncHours >= 36 ? AppColors.amber : AppColors.textLow),
                    ),
                  ],
                ),
              ),
              CircleIconButton(
                icon: pinned ? Icons.push_pin_rounded : Icons.push_pin_outlined,
                onTap: () => _togglePin(p, pinned),
              ),
              const SizedBox(width: 8),
              CircleIconButton(icon: Icons.ios_share_rounded, onTap: () => _showExport(p)),
            ],
          ),
          const SizedBox(height: 14),
          GlassCard(
            glow: p.risk.color,
            child: Column(
              children: [
                Row(
                  children: [
                    PatientAvatar(p, size: 60),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.display(20)),
                          Text(
                            '${p.age} y · ${p.sex}${p.bmi > 0 ? ' · BMI ${p.bmi.toStringAsFixed(1)}' : ''}',
                            style: AppText.body(12.5, color: Colors.white70),
                          ),
                          Text(p.condition, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.body(12.5)),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    ScoreRing(
                      duration: const Duration(milliseconds: 450),
                      value: p.riskScore / 100,
                      size: 60,
                      stroke: 6,
                      colors: [p.risk.color, p.risk.color.withValues(alpha: 0.55)],
                      centerBuilder: (_) => Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text('${p.riskScore}', style: AppText.display(16, height: 1.1)),
                          Text('risk', style: AppText.body(11, color: AppColors.textLow, height: 1.1)),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      RiskChip(p.risk),
                      ModeBadge(p.modeId),
                      if (alerts > 0)
                        ChipTag('$alerts open alert${alerts == 1 ? '' : 's'}',
                            color: AppColors.coral, icon: Icons.notifications_active_rounded),
                      if (visit != null)
                        ChipTag(visitLabel(visit), color: AppColors.lavender, icon: Icons.event_rounded),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: _PdQuickAction(
                        Icons.chat_bubble_rounded,
                        unread > 0 ? 'Chat ($unread)' : 'Chat',
                        AppColors.sky,
                        () => context.push('/doctor/chat/${p.id}'),
                      ),
                    ),
                    Expanded(
                      child: _PdQuickAction(
                        Icons.call_rounded,
                        'Call',
                        AppColors.mint,
                        () => showNuviaSnack(context, 'Calling ${p.phone}…', icon: Icons.call_rounded),
                      ),
                    ),
                    Expanded(
                      child: _PdQuickAction(
                        Icons.event_available_rounded,
                        'Follow-up',
                        AppColors.lavender,
                        () => bookFollowUp(context, ref, p),
                      ),
                    ),
                    Expanded(
                      child: _PdQuickAction(Icons.note_add_rounded, 'Add note', AppColors.amber, () => _addNote(p)),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _rangePicker(int recorded, int days) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SegmentedPill(
          options: const ['7 nights', '14 nights', '30 nights'],
          index: _range,
          height: 38,
          onChanged: (i) => setState(() => _range = i),
        ),
        const SizedBox(height: 8),
        Text('$recorded of $days nights recorded', style: AppText.body(11.5, color: AppColors.textLow)),
      ],
    );
  }

  // ───────────── Summary ─────────────

  List<Widget> _summary(DoctorPatient p, List<DoctorAlert> openAlerts) {
    final last = p.lastNight!;
    final trend = p.withinDays(14).reversed.toList();
    return [
      // Snapshot
      GlassCard(
        child: Column(
          children: [
            const CardTitle(
              'Clinical snapshot',
              icon: Icons.monitor_heart_rounded,
              color: AppColors.teal,
              subtitle: '14-night averages · change vs the previous week',
            ),
            Row(
              children: [
                ScoreRing(
                  duration: const Duration(milliseconds: 450),
                  value: p.avgScore / 100,
                  size: 104,
                  stroke: 9,
                  colors: [AppColors.score(p.avgScore), AppColors.sky],
                  centerBuilder: (_) => Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AnimatedNumber(value: p.avgScore, style: AppText.display(26)),
                      Text('sleep score', style: AppText.body(11)),
                    ],
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: _PdStat('Sleep', p.avgHours, ' h', AppColors.teal,
                                decimals: 1, delta: p.weekDelta((n) => n.hours)),
                          ),
                          Expanded(
                            child: _PdStat('Efficiency', p.avgEfficiency, '%', AppColors.sky,
                                delta: p.weekDelta((n) => n.efficiency)),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: _PdStat('RDI', p.avgRdi, '/h', rdiColor(p.avgRdi),
                                decimals: 1, delta: p.weekDelta((n) => n.rdi), goodWhenUp: false),
                          ),
                          Expanded(
                            child: _PdStat('Heart', p.avgHeart, ' bpm', AppColors.coral,
                                delta: p.weekDelta((n) => n.heartRate), goodWhenUp: false),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
      const SizedBox(height: 12),

      // Findings
      GlassCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const CardTitle(
              'Automated findings',
              icon: Icons.auto_awesome_rounded,
              subtitle: 'Generated from sensor data · review before acting',
            ),
            for (final f in p.findings)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    IconBubble(f.icon, color: f.color, size: 32),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(f.title, style: AppText.body(13.5, color: AppColors.textHi, weight: FontWeight.w700)),
                          const SizedBox(height: 2),
                          Text(f.detail, style: AppText.body(12, height: 1.35)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),

      // Open alerts
      if (openAlerts.isNotEmpty) ...[
        SectionHeader('Open alerts (${openAlerts.length})'),
        for (final a in openAlerts)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: DoctorAlertTile(
              alert: a,
              showPatient: false,
              onReview: () {
                ref.read(reviewedAlertsProvider.notifier).update((s) => {...s, a.id});
                showNuviaSnack(context, 'Alert marked as reviewed', icon: Icons.done_rounded);
              },
            ),
          ),
      ],

      // Last night
      const SectionHeader('Last recorded night'),
      GlassCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CardTitle(
              niceDate(last.date),
              icon: Icons.bedtime_rounded,
              color: AppColors.violet,
              subtitle: '${last.bedtime} → ${last.wake} · ${last.hours} h asleep',
              trailing: ChipTag('Score ${last.score}', color: AppColors.score(last.score)),
            ),
            PatientHypnogram(night: last),
            const SizedBox(height: 10),
            Wrap(
              spacing: 12,
              runSpacing: 6,
              children: [
                DoctorLegend(kStageColors[3], 'Deep', value: '${last.deepPct}%'),
                DoctorLegend(kStageColors[2], 'Light', value: '${last.lightPct}%'),
                DoctorLegend(kStageColors[1], 'REM', value: '${last.remPct}%'),
                DoctorLegend(kStageColors[0], 'Awake', value: '${last.awakePct}%'),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                _PdMiniCell('Latency', '${last.latencyMin} min', AppColors.lavender),
                _PdMiniCell('Wake-ups', '${last.awakenings}', AppColors.amber),
                _PdMiniCell('Heart', '${last.heartRate} bpm', AppColors.coral),
                _PdMiniCell('RDI', last.rdi.toStringAsFixed(1), rdiColor(last.rdi)),
              ],
            ),
            if (last.note != null) ...[
              const SizedBox(height: 12),
              _PdNoteBanner(last.note!),
            ],
          ],
        ),
      ),

      // Score trend
      const SectionHeader('Sleep score · 14 nights'),
      GlassCard(
        padding: const EdgeInsets.fromLTRB(14, 16, 14, 12),
        child: TrendChart(
          series: [TrendSeries('Score', p.scoreSeries, AppColors.score(p.avgScore), fill: true)],
          labels: [for (final n in trend) '${n.date.day}'],
          minY: 30,
          maxY: 100,
          thresholds: const [ChartThreshold(70, AppColors.mint, 'Good')],
        ),
      ),

      // Profile
      const SectionHeader('Patient profile'),
      GlassCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            InfoRow('Age · sex', '${p.age} · ${p.sex}'),
            if (p.heightCm > 0) InfoRow('Height · weight', '${p.heightCm} cm · ${p.weightKg} kg'),
            if (p.bmi > 0) InfoRow('BMI', p.bmi.toStringAsFixed(1), valueColor: p.bmi >= 30 ? AppColors.amber : null),
            if (p.phone.isNotEmpty) InfoRow('Phone', p.phone),
            if (p.sharedSince != null) InfoRow('Sharing since', shortDate(p.sharedSince!)),
            InfoRow('Sleep goal', '${p.goalHours.toStringAsFixed(0)} h per night'),
            InfoRow('Diagnoses', p.diagnoses.isEmpty ? 'None recorded' : p.diagnoses.join('\n')),
            InfoRow('Medications', p.medications.isEmpty ? 'None' : p.medications.join('\n')),
            InfoRow(
              'Allergies',
              p.allergies.isEmpty ? 'None known' : p.allergies.join(', '),
              valueColor: p.allergies.isEmpty ? null : AppColors.coral,
            ),
            const SizedBox(height: 10),
            Text('Shared with you', style: AppText.body(11.5, color: AppColors.textLow)),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final s in p.consentScopes) ChipTag(s, color: AppColors.teal, icon: Icons.check_rounded),
              ],
            ),
          ],
        ),
      ),
    ];
  }

  // ───────────── Sleep ─────────────

  List<Widget> _sleep(DoctorPatient p, List<PatientNight> w, List<PatientNight> asc, int days) {
    final labels = [for (final n in asc) '${n.date.day}'];
    double a(num Function(PatientNight) f) => DoctorPatient.avgOf(w, f);
    final spread = p.bedtimeSpread(days);
    final k = '$days';

    return [
      _rangePicker(w.length, days),
      const SizedBox(height: 12),
      Row(
        children: [
          Expanded(child: _PdSmallKpi('Avg sleep', '${a((n) => n.hours).toStringAsFixed(1)} h', AppColors.teal)),
          const SizedBox(width: 8),
          Expanded(child: _PdSmallKpi('Efficiency', '${a((n) => n.efficiency).round()}%', AppColors.sky)),
          const SizedBox(width: 8),
          Expanded(child: _PdSmallKpi('Latency', '${a((n) => n.latencyMin).round()} min', AppColors.lavender)),
        ],
      ),
      const SectionHeader('Sleep duration'),
      GlassCard(
        padding: const EdgeInsets.fromLTRB(14, 16, 14, 10),
        child: Column(
          children: [
            SleepHoursBars(key: ValueKey('hours$k'), nights: w, goal: p.goalHours),
            const SizedBox(height: 8),
            const Wrap(
              spacing: 12,
              runSpacing: 6,
              alignment: WrapAlignment.center,
              children: [
                DoctorLegend(AppColors.teal, 'Goal met'),
                DoctorLegend(AppColors.sky, 'Slightly short'),
                DoctorLegend(AppColors.amber, 'Short'),
              ],
            ),
          ],
        ),
      ),
      const SectionHeader('Sleep stages'),
      GlassCard(
        padding: const EdgeInsets.fromLTRB(14, 16, 14, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            StageBars(key: ValueKey('stages$k'), nights: asc),
            const SizedBox(height: 10),
            Wrap(
              spacing: 12,
              runSpacing: 6,
              children: [
                DoctorLegend(kStageColors[3], 'Deep', value: '${a((n) => n.deepPct).round()}%'),
                DoctorLegend(kStageColors[2], 'Light', value: '${a((n) => n.lightPct).round()}%'),
                DoctorLegend(kStageColors[1], 'REM', value: '${a((n) => n.remPct).round()}%'),
                DoctorLegend(kStageColors[0], 'Awake', value: '${a((n) => n.awakePct).round()}%'),
              ],
            ),
          ],
        ),
      ),
      const SectionHeader('Sleep schedule'),
      GlassCard(
        padding: const EdgeInsets.fromLTRB(14, 16, 14, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SleepWindowChart(key: ValueKey('window$k'), nights: asc, goal: p.goalHours),
            const SizedBox(height: 10),
            Text(
              'Average lights-out ${clockFrom18(a((n) => n.bedMin).round())} · '
              'up at ${clockFrom18(a((n) => n.wakeMin).round())}',
              style: AppText.body(12.5, color: AppColors.textHi, weight: FontWeight.w600),
            ),
            const SizedBox(height: 2),
            Text(
              spread >= 40
                  ? 'Irregular · bedtime varies by ±${spread.round()} min'
                  : 'Regular · bedtime varies by ±${spread.round()} min',
              style: AppText.body(11.5, color: spread >= 40 ? AppColors.amber : AppColors.mint),
            ),
          ],
        ),
      ),
      const SectionHeader('Efficiency & time to fall asleep'),
      GlassCard(
        padding: const EdgeInsets.fromLTRB(14, 16, 14, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Sleep efficiency (%)', style: AppText.body(12, color: AppColors.textHi, weight: FontWeight.w600)),
            const SizedBox(height: 6),
            TrendChart(
              key: ValueKey('eff$k'),
              series: [
                TrendSeries('Efficiency', [for (final n in asc) n.efficiency.toDouble()], AppColors.sky, fill: true)
              ],
              labels: labels,
              height: 130,
              thresholds: const [ChartThreshold(85, AppColors.mint, 'Target 85')],
            ),
            const SizedBox(height: 14),
            Text('Time to fall asleep (min)',
                style: AppText.body(12, color: AppColors.textHi, weight: FontWeight.w600)),
            const SizedBox(height: 6),
            NightBars(
              key: ValueKey('lat$k'),
              values: [for (final n in asc) n.latencyMin.toDouble()],
              color: AppColors.lavender,
              labels: labels,
              threshold: const ChartThreshold(30, AppColors.amber, '30 min'),
            ),
          ],
        ),
      ),
      const SectionHeader('Awakenings & bed exits'),
      GlassCard(
        padding: const EdgeInsets.fromLTRB(14, 16, 14, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TrendChart(
              key: ValueKey('wake$k'),
              series: [
                TrendSeries('Awakenings', [for (final n in asc) n.awakenings.toDouble()], AppColors.amber),
                TrendSeries('Bed exits', [for (final n in asc) n.bedExits.toDouble()], AppColors.pink, dashed: true),
              ],
              labels: labels,
              height: 130,
              minY: 0,
            ),
            const SizedBox(height: 8),
            const Wrap(
              spacing: 14,
              children: [
                DoctorLegend(AppColors.amber, 'Awakenings (movement)'),
                DoctorLegend(AppColors.pink, 'Bed exits (pressure)'),
              ],
            ),
          ],
        ),
      ),
    ];
  }

  // ───────────── Vitals ─────────────

  List<Widget> _vitals(List<PatientNight> w, List<PatientNight> asc, int days) {
    final labels = [for (final n in asc) '${n.date.day}'];
    double a(num Function(PatientNight) f) => DoctorPatient.avgOf(w, f);
    final peak = w.isEmpty ? 0 : w.map((n) => n.hrMax).reduce(math.max);
    final low = w.isEmpty ? 0 : w.map((n) => n.hrMin).reduce(math.min);
    final rdi = a((n) => n.rdi);
    final temp = a((n) => n.roomTemp);
    final hum = a((n) => n.humidity);
    final co2 = a((n) => n.co2);
    final k = '$days';

    return [
      _rangePicker(w.length, days),
      const SectionHeader('Heart rate'),
      GlassCard(
        padding: const EdgeInsets.fromLTRB(14, 16, 14, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                _PdValue('Average', '${a((n) => n.heartRate).round()}', 'bpm', AppColors.coral),
                _PdValue('Lowest', '$low', 'bpm', AppColors.sky),
                _PdValue('Peak', '$peak', 'bpm', peak >= 115 ? AppColors.coral : AppColors.amber),
              ],
            ),
            const SizedBox(height: 12),
            TrendChart(
              key: ValueKey('hr$k'),
              series: [
                TrendSeries('Average', [for (final n in asc) n.heartRate.toDouble()], AppColors.coral)
              ],
              bandLow: [for (final n in asc) n.hrMin.toDouble()],
              bandHigh: [for (final n in asc) n.hrMax.toDouble()],
              bandColor: AppColors.coral,
              labels: labels,
              thresholds: const [ChartThreshold(115, AppColors.coral, 'Spike')],
            ),
            const SizedBox(height: 6),
            Text('Line: nightly average · shaded: lowest to highest (ADXL355)',
                style: AppText.body(11, color: AppColors.textLow)),
          ],
        ),
      ),
      const SectionHeader('Breathing'),
      GlassCard(
        padding: const EdgeInsets.fromLTRB(14, 16, 14, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                _PdValue('Rate', a((n) => n.respiration).toStringAsFixed(1), '/min', AppColors.sky),
                _PdValue('Disturbances', rdi.toStringAsFixed(1), '/h', rdiColor(rdi)),
                _PdValue('Band', rdiBand(rdi), '', rdiColor(rdi)),
              ],
            ),
            const SizedBox(height: 12),
            Text('Breathing disturbances per hour',
                style: AppText.body(12, color: AppColors.textHi, weight: FontWeight.w600)),
            const SizedBox(height: 6),
            TrendChart(
              key: ValueKey('rdi$k'),
              series: [
                TrendSeries('Disturbances', [for (final n in asc) n.rdi], AppColors.amber, fill: true)
              ],
              labels: labels,
              minY: 0,
              thresholds: const [
                ChartThreshold(5, AppColors.sky, 'Mild'),
                ChartThreshold(15, AppColors.amber, 'Moderate'),
                ChartThreshold(30, AppColors.coral, 'Severe'),
              ],
            ),
            const SizedBox(height: 14),
            Text('Breathing rate (/min)', style: AppText.body(12, color: AppColors.textHi, weight: FontWeight.w600)),
            const SizedBox(height: 6),
            TrendChart(
              key: ValueKey('resp$k'),
              series: [
                TrendSeries('Rate', [for (final n in asc) n.respiration.toDouble()], AppColors.sky)
              ],
              labels: labels,
              height: 120,
              thresholds: const [ChartThreshold(12, AppColors.textLow), ChartThreshold(20, AppColors.textLow, '20')],
            ),
            const SizedBox(height: 6),
            Text(
              'The disturbance index is estimated from the breathing signal. It is not an AHI from a sleep study.',
              style: AppText.body(11, color: AppColors.textLow),
            ),
          ],
        ),
      ),
      const SectionHeader('Snoring & coughing'),
      GlassCard(
        padding: const EdgeInsets.fromLTRB(14, 16, 14, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Snoring (min per night)', style: AppText.body(12, color: AppColors.textHi, weight: FontWeight.w600)),
            const SizedBox(height: 6),
            NightBars(
              key: ValueKey('snore$k'),
              values: [for (final n in asc) n.snoreMin.toDouble()],
              color: AppColors.lilac,
              labels: labels,
              threshold: const ChartThreshold(45, AppColors.amber, '45 min'),
            ),
            const SizedBox(height: 14),
            Text('Cough episodes', style: AppText.body(12, color: AppColors.textHi, weight: FontWeight.w600)),
            const SizedBox(height: 6),
            NightBars(
              key: ValueKey('cough$k'),
              values: [for (final n in asc) n.coughEvents.toDouble()],
              color: AppColors.pink,
              labels: labels,
              threshold: const ChartThreshold(8, AppColors.coral, '8'),
            ),
            const SizedBox(height: 6),
            Text('From the INMP441 microphone. No audio is stored or shared.',
                style: AppText.body(11, color: AppColors.textLow)),
          ],
        ),
      ),
      const SectionHeader('Movement'),
      GlassCard(
        padding: const EdgeInsets.fromLTRB(14, 16, 14, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TrendChart(
              key: ValueKey('move$k'),
              series: [
                TrendSeries('Restlessness', [for (final n in asc) n.movement.toDouble()], AppColors.amber, fill: true)
              ],
              labels: labels,
              height: 120,
              minY: 0,
              maxY: 100,
            ),
            const SizedBox(height: 6),
            Text('Restlessness index from body movement (0 calm – 100 very restless)',
                style: AppText.body(11, color: AppColors.textLow)),
          ],
        ),
      ),
      const SectionHeader('Bedroom environment'),
      Row(
        children: [
          Expanded(
            child: _PdEnvTile(Icons.thermostat_rounded, 'Temperature', '${temp.toStringAsFixed(1)}°C', '18–23 °C ideal',
                temp >= 18 && temp <= 23),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _PdEnvTile(
                Icons.water_drop_rounded, 'Humidity', '${hum.round()}%', '40–60% ideal', hum >= 40 && hum <= 60),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _PdEnvTile(Icons.air_rounded, 'eCO₂', '${co2.round()}', 'ppm · under 1000', co2 < 1000),
          ),
        ],
      ),
    ];
  }

  // ───────────── Insights ─────────────

  void _setThresholds(DoctorPatient p, AlertThresholds t) =>
      ref.read(thresholdsProvider.notifier).update((m) => {...m, p.id: t});

  static String _eventDay(DateTime d) => d.isAfter(DateTime.now()) ? 'Upcoming' : chatDay(d);

  List<Widget> _insights(DoctorPatient p) {
    final th = thresholdsOf(ref, p.id);
    final first = p.name.split(' ').first;

    // ── Forecast: straight line through the last 14 nights, 7 nights ahead.
    final recent = p.withinDays(14).reversed.toList(); // oldest first
    final ys = [for (final n in recent) n.score.toDouble()];
    final count = ys.length;
    const ahead = 7;
    final fit = linearFit(ys);
    final forecast = <double>[];
    final bandLo = <double>[];
    final bandHi = <double>[];
    if (count >= 3) {
      forecast.add(ys.last);
      bandLo.add(ys.last);
      bandHi.add(ys.last);
      for (var k = 1; k <= ahead; k++) {
        final y = (fit.intercept + fit.slope * (count - 1 + k)).clamp(30.0, 100.0).toDouble();
        final spread = fit.sigma * (1 + 0.15 * k);
        forecast.add(y);
        bandLo.add((y - spread).clamp(20.0, 100.0).toDouble());
        bandHi.add((y + spread).clamp(20.0, 100.0).toDouble());
      }
    }
    final lastDate = recent.isEmpty ? dayAgo(0) : recent.last.date;
    final labels = [
      for (final n in recent) '${n.date.day}',
      if (count >= 3)
        for (var k = 1; k <= ahead; k++) '${DateTime(lastDate.year, lastDate.month, lastDate.day + k).day}',
    ];
    final slopeColor = fit.slope > 0.3
        ? AppColors.mint
        : fit.slope < -0.3
            ? AppColors.coral
            : AppColors.textMid;

    // ── Sleep debt, cumulative.
    final debt = p.sleepDebt(14);
    final debtSeries = <double>[];
    var run = 0.0;
    for (final n in recent) {
      run += math.max(0.0, p.goalHours - n.hours);
      debtSeries.add(run);
    }
    final debtColor = debt > 10
        ? AppColors.coral
        : debt > 5
            ? AppColors.amber
            : AppColors.mint;

    // ── Timeline of everything that happened.
    final events = <(DateTime, IconData, Color, String, String)>[];
    final visit = nextVisitOf(ref, p);
    if (visit != null) {
      events.add((visit, Icons.event_rounded, AppColors.lavender, 'Upcoming visit', visitLabel(visit)));
    }
    for (final a in p.alertsWith(th)) {
      events.add((a.date, a.icon, a.level.color, a.title, a.detail));
    }
    final week = dayAgo(7);
    for (final n in p.nights) {
      if (n.note != null && !n.date.isAfter(week)) {
        events.add((n.date, Icons.flag_rounded, AppColors.amber, 'Guardian flag', n.note!));
      }
    }
    for (final note in ref.watch(clinicalNotesProvider)[p.id] ?? const <ClinicalNote>[]) {
      events.add((note.date, Icons.edit_note_rounded, AppColors.teal, 'Note · ${note.tag}', note.text));
    }
    final thread = ref.watch(chatProvider)[p.id];
    if (thread != null) {
      final fromPatient = thread.messages.where((m) => m.from == MsgFrom.patient).toList().reversed.take(3);
      for (final m in fromPatient) {
        events.add((m.time, Icons.chat_bubble_rounded, AppColors.sky, 'Message from $first', m.preview));
      }
    }
    if (p.sharedSince != null) {
      events.add(
          (p.sharedSince!, Icons.share_rounded, AppColors.mint, 'Started sharing data', p.consentScopes.join(' · ')));
    }
    events.sort((a, b) => b.$1.compareTo(a.$1));
    final shown = events.take(14).toList();

    final corr = p.correlations;
    Color corrColor(Correlation c) => c.r.abs() >= 0.6
        ? AppColors.teal
        : c.r.abs() >= 0.3
            ? AppColors.sky
            : AppColors.textLow;

    return [
      // Forecast
      GlassCard(
        padding: const EdgeInsets.fromLTRB(14, 16, 14, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const CardTitle(
              'Sleep score forecast',
              icon: Icons.query_stats_rounded,
              color: AppColors.teal,
              subtitle: 'Trend line from the last 14 nights, projected 7 nights ahead',
            ),
            if (count < 3)
              Text('Not enough recent nights for a forecast.', style: AppText.body(13))
            else ...[
              Row(
                children: [
                  _PdValue('In 7 nights', '${forecast.last.round()}', 'score', AppColors.score(forecast.last)),
                  _PdValue('Likely range', '${bandLo.last.round()}–${bandHi.last.round()}', '', AppColors.textHi),
                  _PdValue(
                    'Trend',
                    '${fit.slope >= 0 ? '+' : ''}${fit.slope.toStringAsFixed(1)}',
                    '/night',
                    slopeColor,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TrendChart(
                series: [
                  TrendSeries('Recorded', ys, AppColors.score(p.avgScore), fill: true),
                  TrendSeries('Forecast', forecast, AppColors.lavender, dashed: true, start: count - 1),
                ],
                bandLow: bandLo,
                bandHigh: bandHi,
                bandStart: count - 1,
                bandColor: AppColors.lavender,
                labels: labels,
                minY: 30,
                maxY: 100,
                thresholds: const [ChartThreshold(70, AppColors.mint, 'Good')],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 14,
                runSpacing: 6,
                children: [
                  DoctorLegend(AppColors.score(p.avgScore), 'Recorded'),
                  const DoctorLegend(AppColors.lavender, 'Forecast · shaded = likely range'),
                ],
              ),
              const SizedBox(height: 6),
              Text('A simple statistical projection. Use it as a guide, not a prediction.',
                  style: AppText.body(11, color: AppColors.textLow)),
            ],
          ],
        ),
      ),
      const SizedBox(height: 12),

      // Sleep debt
      GlassCard(
        padding: const EdgeInsets.fromLTRB(14, 16, 14, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CardTitle(
              'Sleep debt',
              icon: Icons.battery_alert_rounded,
              color: debtColor,
              subtitle: 'Hours below the ${p.goalHours.toStringAsFixed(0)} h goal · last 14 nights',
            ),
            Row(
              children: [
                Text('${debt.toStringAsFixed(1)} h', style: AppText.display(26, color: debtColor)),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    debt < 1
                        ? 'Essentially no debt. Sleep need is being met.'
                        : 'About ${(debt * 60 / math.max(1, recent.length)).round()} min short per recorded night.',
                    style: AppText.body(12),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            TrendChart(
              series: [TrendSeries('Debt', debtSeries, debtColor, fill: true)],
              labels: [for (final n in recent) '${n.date.day}'],
              height: 110,
              minY: 0,
            ),
          ],
        ),
      ),

      // Correlations
      const SectionHeader('What moves together'),
      GlassCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Pearson correlation across the last 30 nights. A link does not prove cause.',
                style: AppText.body(11.5, color: AppColors.textLow)),
            const SizedBox(height: 14),
            if (corr.isEmpty)
              Text('Not enough nights yet.', style: AppText.body(13))
            else
              for (final c in corr.take(4))
                Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ScatterMini(xs: c.xs, ys: c.ys, color: corrColor(c), size: 66),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(c.title, style: AppText.body(13.5, color: AppColors.textHi, weight: FontWeight.w700)),
                            const SizedBox(height: 4),
                            ChipTag('${c.strength} · r = ${c.r.toStringAsFixed(2)}', color: corrColor(c)),
                            const SizedBox(height: 4),
                            Text(c.sentence, style: AppText.body(12, height: 1.35)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
          ],
        ),
      ),

      // Thresholds
      SectionHeader(
        'Alert thresholds',
        action: th.isDefault ? null : 'Reset',
        onAction: () => _setThresholds(p, const AlertThresholds()),
      ),
      GlassCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text("Tune when $first's data raises an alert. The risk score keeps using standard values.",
                style: AppText.body(12)),
            const SizedBox(height: 8),
            _PdSlider(
              label: 'Breathing · warning at',
              value: th.rdiWarn,
              min: 5,
              max: 25,
              divisions: 20,
              unit: ' /h',
              onChanged: (v) =>
                  _setThresholds(p, th.copyWith(rdiWarn: v, rdiCritical: math.max(th.rdiCritical, v + 5))),
            ),
            _PdSlider(
              label: 'Breathing · critical at',
              value: th.rdiCritical,
              min: 15,
              max: 50,
              divisions: 35,
              unit: ' /h',
              onChanged: (v) => _setThresholds(p, th.copyWith(rdiCritical: math.max(v, th.rdiWarn + 5))),
            ),
            _PdSlider(
              label: 'Heart-rate spike at',
              value: th.hrSpike,
              min: 90,
              max: 150,
              divisions: 12,
              unit: ' bpm',
              onChanged: (v) => _setThresholds(p, th.copyWith(hrSpike: v)),
            ),
            _PdSlider(
              label: 'Short sleep below',
              value: th.shortSleep,
              min: 3,
              max: 7,
              divisions: 8,
              unit: ' h',
              decimals: 1,
              onChanged: (v) => _setThresholds(p, th.copyWith(shortSleep: v)),
            ),
            _PdSlider(
              label: 'Cough episodes from',
              value: th.cough,
              min: 3,
              max: 15,
              divisions: 12,
              unit: '',
              onChanged: (v) => _setThresholds(p, th.copyWith(cough: v)),
            ),
            _PdSlider(
              label: 'Bed exits from',
              value: th.bedExits,
              min: 2,
              max: 8,
              divisions: 6,
              unit: '',
              onChanged: (v) => _setThresholds(p, th.copyWith(bedExits: v)),
            ),
            const SizedBox(height: 4),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.sky.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  const Icon(Icons.notifications_active_rounded, size: 16, color: AppColors.sky),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      () {
                        final n = p.alertsWith(th).length;
                        return '$n alert${n == 1 ? '' : 's'} in the last 7 nights with these settings';
                      }(),
                      style: AppText.body(12, color: AppColors.textHi),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),

      // Timeline
      const SectionHeader('Clinical timeline'),
      GlassCard(
        padding: const EdgeInsets.fromLTRB(14, 16, 14, 6),
        child: Column(
          children: [
            for (var i = 0; i < shown.length; i++)
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(
                      width: 30,
                      child: Column(
                        children: [
                          Container(
                            width: 26,
                            height: 26,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: shown[i].$3.withValues(alpha: 0.18),
                              border: Border.all(color: shown[i].$3.withValues(alpha: 0.5)),
                            ),
                            child: Icon(shown[i].$2, size: 14, color: shown[i].$3),
                          ),
                          if (i < shown.length - 1)
                            Expanded(child: Container(width: 2, color: Colors.white.withValues(alpha: 0.08))),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(shown[i].$4,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppText.body(13, color: AppColors.textHi, weight: FontWeight.w700)),
                                ),
                                Text(_eventDay(shown[i].$1), style: AppText.body(11, color: AppColors.textLow)),
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text(shown[i].$5, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.body(12)),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    ];
  }

  // ───────────── Nights ─────────────

  List<Widget> _nights(DoctorPatient p) {
    final list = _flaggedOnly ? p.nights.where((n) => n.note != null).toList() : p.nights;
    return [
      SegmentedPill(
        options: ['All nights (${p.nights.length})', 'Flagged (${p.flaggedCount})'],
        index: _flaggedOnly ? 1 : 0,
        height: 40,
        onChanged: (i) => setState(() => _flaggedOnly = i == 1),
      ),
      const SizedBox(height: 12),
      if (list.isEmpty)
        GlassCard(child: Text('No flagged nights.', style: AppText.body(13.5)))
      else
        for (var i = 0; i < list.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _PdNightTile(night: list[i], initiallyOpen: i == 0),
          ),
    ];
  }

  // ───────────── Care ─────────────

  List<Widget> _care(DoctorPatient p, DateTime? visit) {
    final notes = ref.watch(clinicalNotesProvider)[p.id] ?? const <ClinicalNote>[];
    final plan = ref.watch(carePlanProvider)[p.id] ?? const <CareTask>[];
    final done = plan.where((t) => t.done).length;

    return [
      GlassCard(
        gradient: LinearGradient(
          colors: [AppColors.lavender.withValues(alpha: 0.2), AppColors.teal.withValues(alpha: 0.08)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        child: Row(
          children: [
            const IconBubble(Icons.event_rounded, color: AppColors.lavender, size: 44),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Next visit', style: AppText.body(12, color: AppColors.textLow)),
                  Text(visit == null ? 'Not booked' : visitLabel(visit), style: AppText.display(16)),
                ],
              ),
            ),
            Pressable(
              onTap: () => bookFollowUp(context, ref, p),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                decoration: BoxDecoration(gradient: AppColors.aurora, borderRadius: BorderRadius.circular(14)),
                child: Text(visit == null ? 'Book' : 'Change',
                    style: AppText.body(12.5, color: Colors.white, weight: FontWeight.w700)),
              ),
            ),
          ],
        ),
      ),
      SectionHeader('Care plan', action: plan.isEmpty ? null : '$done of ${plan.length} done'),
      GlassCard(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (plan.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text('No tasks yet.', style: AppText.body(13)),
              ),
            for (var i = 0; i < plan.length; i++)
              Pressable(
                onTap: () => ref.read(carePlanProvider.notifier).toggle(p.id, i),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(
                    children: [
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 220),
                        width: 22,
                        height: 22,
                        decoration: BoxDecoration(
                          color: plan[i].done ? AppColors.mint : Colors.transparent,
                          borderRadius: BorderRadius.circular(7),
                          border: Border.all(color: plan[i].done ? AppColors.mint : AppColors.textLow, width: 1.6),
                        ),
                        child: plan[i].done ? const Icon(Icons.check_rounded, size: 15, color: AppColors.bgDeep) : null,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          plan[i].title,
                          style: AppText.body(
                            13.5,
                            color: plan[i].done ? AppColors.textLow : AppColors.textHi,
                            weight: FontWeight.w600,
                          ).copyWith(decoration: plan[i].done ? TextDecoration.lineThrough : null),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 4),
            Pressable(
              onTap: () => _addTask(p),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.add_circle_rounded, size: 18, color: AppColors.lavender),
                    const SizedBox(width: 6),
                    Text('Add task', style: AppText.body(13, color: AppColors.lavender, weight: FontWeight.w700)),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
      SectionHeader('Clinical notes', action: 'Add note', onAction: () => _addNote(p)),
      if (notes.isEmpty)
        GlassCard(child: Text('No notes yet.', style: AppText.body(13.5)))
      else
        for (final n in notes)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: GlassCard(
              padding: const EdgeInsets.all(14),
              radius: 20,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      ChipTag(n.tag, color: _tagColor(n.tag)),
                      const Spacer(),
                      Text('${shortDate(n.date)} · ${n.author}', style: AppText.body(11, color: AppColors.textLow)),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(n.text, style: AppText.body(13, color: AppColors.textHi, height: 1.4)),
                ],
              ),
            ),
          ),
      const SectionHeader('Reports'),
      GlassCard(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        child: Column(children: _reportRows(p, null)),
      ),
      const SizedBox(height: 14),
      Center(
        child: Text('Shared with consent · Estimated from mattress sensors · Not a medical device',
            textAlign: TextAlign.center, style: AppText.body(11, color: AppColors.textLow)),
      ),
    ];
  }

  // ───────────── Actions ─────────────

  static Color _tagColor(String tag) => switch (tag) {
        'Plan' => AppColors.teal,
        'Medication' => AppColors.pink,
        'Follow-up' => AppColors.amber,
        _ => AppColors.lavender,
      };

  void _togglePin(DoctorPatient p, bool pinned) {
    ref.read(pinnedPatientsProvider.notifier).update((s) => pinned ? ({...s}..remove(p.id)) : {...s, p.id});
    showNuviaSnack(context, pinned ? 'Unpinned ${p.name}' : 'Pinned ${p.name} to your list',
        icon: Icons.push_pin_rounded);
  }

  Future<void> _addNote(DoctorPatient p) async {
    final result = await showNuviaSheet<(String, String)>(
      context,
      builder: (_) => const _PdTextSheet(
        title: 'New clinical note',
        hint: 'What did you observe or decide?',
        tags: ['Note', 'Plan', 'Medication', 'Follow-up'],
      ),
    );
    if (result == null || !mounted) return;
    final (text, tag) = result;
    ref.read(clinicalNotesProvider.notifier).add(p.id, ClinicalNote(date: DateTime.now(), text: text, tag: tag));
    setState(() => _tab = 5);
    showNuviaSnack(context, "Note saved to ${p.name}'s record", icon: Icons.note_add_rounded);
  }

  Future<void> _addTask(DoctorPatient p) async {
    final result = await showNuviaSheet<(String, String)>(
      context,
      builder: (_) => const _PdTextSheet(title: 'New care-plan task', hint: 'For example: repeat blood test'),
    );
    if (result == null || !mounted) return;
    ref.read(carePlanProvider.notifier).add(p.id, result.$1);
  }

  List<Widget> _reportRows(DoctorPatient p, BuildContext? sheet) {
    void done(String msg) {
      if (sheet != null) Navigator.pop(sheet);
      showNuviaSnack(context, msg, icon: Icons.ios_share_rounded);
    }

    return [
      _PdReportRow(
        Icons.picture_as_pdf_rounded,
        'Clinical summary (PDF)',
        'Findings, trends and the last 14 nights',
        () async {
          if (sheet != null) Navigator.pop(sheet);
          final slug = p.name.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '-');
          try {
            final bytes = await patientSummaryPdf(p);
            if (!mounted) return;
            final note = await deliverFile(context,
                fileName: datedFileName('clinical-summary-$slug', 'pdf'), bytes: bytes, mimeType: 'application/pdf');
            if (mounted) showNuviaSnack(context, note, icon: Icons.picture_as_pdf_rounded);
          } catch (_) {
            if (mounted) showNuviaSnack(context, "The PDF couldn't be created. Try again.", icon: Icons.error_outline_rounded);
          }
        },
      ),
      _PdReportRow(
        Icons.table_chart_rounded,
        'Raw nightly data (CSV)',
        'All ${p.nights.length} nights, every sensor',
        () {
          if (sheet != null) Navigator.pop(sheet);
          final slug = p.name.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '-');
          showCsvSheet(context, fileName: csvFileName('patient-$slug'), csv: patientNightsCsv(p));
        },
      ),
      _PdReportRow(
        Icons.send_rounded,
        'Share summary with patient',
        "Appears in the patient's NUVIA app",
        () => done('Summary shared with ${p.name}'),
      ),
    ];
  }

  void _showExport(DoctorPatient p) {
    showNuviaSheet<void>(
      context,
      builder: (sheet) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 14, 22, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const _PdHandle(),
              const SizedBox(height: 18),
              Text('Export · ${p.name}', style: AppText.display(20)),
              const SizedBox(height: 8),
              ..._reportRows(p, sheet),
            ],
          ),
        ),
      ),
    );
  }

  Widget _locked() {
    return StarfieldBackground(
      animate: false, // still sky keeps this data-heavy screen light
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CircleIconButton(icon: Icons.arrow_back_rounded, onTap: _back),
                const Spacer(),
                const Center(child: IconBubble(Icons.lock_rounded, size: 72)),
                const SizedBox(height: 16),
                Center(child: Text('No shared data yet', style: AppText.display(20))),
                const SizedBox(height: 6),
                Center(
                  child: Text('Patients choose what to share with you.',
                      textAlign: TextAlign.center, style: AppText.body(14)),
                ),
                const Spacer(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ───────────────────────── Private building blocks ─────────────────────────

class _PdTabsHeader extends SliverPersistentHeaderDelegate {
  _PdTabsHeader({required this.child});
  final Widget child;

  @override
  double get minExtent => 58;

  @override
  double get maxExtent => 58;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    return Container(
      color: overlapsContent ? AppColors.bgTop.withValues(alpha: 0.97) : Colors.transparent,
      alignment: Alignment.center,
      child: child,
    );
  }

  @override
  bool shouldRebuild(_PdTabsHeader oldDelegate) => true;
}

class _PdHandle extends StatelessWidget {
  const _PdHandle();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        width: 40,
        height: 4,
        decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(2)),
      ),
    );
  }
}

class _PdQuickAction extends StatelessWidget {
  const _PdQuickAction(this.icon, this.label, this.color, this.onTap);
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      child: Column(
        children: [
          IconBubble(icon, color: color, size: 40),
          const SizedBox(height: 5),
          Text(label, maxLines: 1, style: AppText.body(11, color: AppColors.textHi, weight: FontWeight.w600)),
        ],
      ),
    );
  }
}

class _PdStat extends StatelessWidget {
  const _PdStat(this.label, this.value, this.suffix, this.color,
      {this.decimals = 0, this.delta, this.goodWhenUp = true});
  final String label;
  final double value;
  final String suffix;
  final Color color;
  final int decimals;
  final double? delta;
  final bool goodWhenUp;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(width: 7, height: 7, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
            const SizedBox(width: 5),
            Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.body(11))),
          ],
        ),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: AnimatedNumber(value: value, decimals: decimals, suffix: suffix, style: AppText.display(18)),
        ),
        if (delta != null) DeltaBadge(delta!, goodWhenUp: goodWhenUp),
      ],
    );
  }
}

class _PdMiniCell extends StatelessWidget {
  const _PdMiniCell(this.label, this.value, this.color);
  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: AppText.body(11, color: AppColors.textLow)),
          const SizedBox(height: 2),
          Text(value, maxLines: 1, style: AppText.body(13, color: color, weight: FontWeight.w700)),
        ],
      ),
    );
  }
}

class _PdNoteBanner extends StatelessWidget {
  const _PdNoteBanner(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.amber.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          const Icon(Icons.flag_rounded, color: AppColors.amber, size: 16),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: AppText.body(12, color: AppColors.textHi))),
        ],
      ),
    );
  }
}

class _PdSmallKpi extends StatelessWidget {
  const _PdSmallKpi(this.label, this.value, this.color);
  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      radius: 18,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, maxLines: 1, style: AppText.body(11, color: AppColors.textLow)),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(value, style: AppText.display(17, color: color)),
          ),
        ],
      ),
    );
  }
}

class _PdValue extends StatelessWidget {
  const _PdValue(this.label, this.value, this.unit, this.color);
  final String label;
  final String value;
  final String unit;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, maxLines: 1, style: AppText.body(11, color: AppColors.textLow)),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(value, style: AppText.display(18, color: color)),
                if (unit.isNotEmpty) ...[
                  const SizedBox(width: 3),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 3),
                    child: Text(unit, style: AppText.body(11, color: AppColors.textLow)),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PdEnvTile extends StatelessWidget {
  const _PdEnvTile(this.icon, this.label, this.value, this.hint, this.ok);
  final IconData icon;
  final String label;
  final String value;
  final String hint;
  final bool ok;

  @override
  Widget build(BuildContext context) {
    final c = ok ? AppColors.mint : AppColors.amber;
    return GlassCard(
      padding: const EdgeInsets.all(12),
      radius: 18,
      borderColor: c.withValues(alpha: 0.3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: c),
              const Spacer(),
              Icon(ok ? Icons.check_circle_rounded : Icons.error_outline_rounded, size: 15, color: c),
            ],
          ),
          const SizedBox(height: 8),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(value, style: AppText.display(17)),
          ),
          Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.body(11, color: AppColors.textHi)),
          Text(hint, maxLines: 2, style: AppText.body(11, color: AppColors.textLow)),
        ],
      ),
    );
  }
}

class _PdReportRow extends StatelessWidget {
  const _PdReportRow(this.icon, this.title, this.subtitle, this.onTap);
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            IconBubble(icon, color: AppColors.sky, size: 38),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: AppText.body(13.5, color: AppColors.textHi, weight: FontWeight.w700)),
                  Text(subtitle, style: AppText.body(11.5, color: AppColors.textLow)),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: AppColors.textLow),
          ],
        ),
      ),
    );
  }
}

/// Bottom sheet with a text field (and optional tags). Pops (text, tag).
class _PdTextSheet extends StatefulWidget {
  const _PdTextSheet({required this.title, required this.hint, this.tags = const []});
  final String title;
  final String hint;
  final List<String> tags;

  @override
  State<_PdTextSheet> createState() => _PdTextSheetState();
}

class _PdTextSheetState extends State<_PdTextSheet> {
  final _c = TextEditingController();
  late String _tag = widget.tags.isEmpty ? '' : widget.tags.first;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _save() {
    final t = _c.text.trim();
    if (t.isEmpty) return;
    Navigator.pop(context, (t, _tag));
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(22, 14, 22, MediaQuery.viewInsetsOf(context).bottom + 22),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _PdHandle(),
          const SizedBox(height: 18),
          Text(widget.title, style: AppText.display(20)),
          const SizedBox(height: 14),
          if (widget.tags.isNotEmpty) ...[
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final t in widget.tags)
                  FilterPill(label: t, selected: _tag == t, onTap: () => setState(() => _tag = t)),
              ],
            ),
            const SizedBox(height: 14),
          ],
          TextField(
            controller: _c,
            autofocus: true,
            minLines: 3,
            maxLines: 6,
            textCapitalization: TextCapitalization.sentences,
            style: AppText.body(14, color: AppColors.textHi),
            cursorColor: AppColors.lavender,
            decoration: InputDecoration(
              hintText: widget.hint,
              hintStyle: AppText.body(14, color: AppColors.textLow),
              filled: true,
              fillColor: Colors.white.withValues(alpha: 0.06),
              contentPadding: const EdgeInsets.all(14),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
            ),
          ),
          const SizedBox(height: 16),
          GradientButton(label: 'Save', icon: Icons.check_rounded, onPressed: _save),
        ],
      ),
    );
  }
}

/// One night: collapsed summary, tap to see the full sensor breakdown.
class _PdNightTile extends StatefulWidget {
  const _PdNightTile({required this.night, this.initiallyOpen = false});
  final PatientNight night;
  final bool initiallyOpen;

  @override
  State<_PdNightTile> createState() => _PdNightTileState();
}

class _PdNightTileState extends State<_PdNightTile> {
  late bool _open = widget.initiallyOpen;

  Widget _cell(String label, String value, Color color) => Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: AppText.body(11, color: AppColors.textLow)),
            const SizedBox(height: 2),
            Text(value, maxLines: 1, style: AppText.body(13, color: color, weight: FontWeight.w700)),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final n = widget.night;
    final c = AppColors.score(n.score);
    return GlassCard(
      padding: const EdgeInsets.all(14),
      radius: 20,
      onTap: () => setState(() => _open = !_open),
      child: AnimatedSize(
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOutCubic,
        alignment: Alignment.topCenter,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: c.withValues(alpha: 0.16),
                    border: Border.all(color: c.withValues(alpha: 0.5)),
                  ),
                  child: Text('${n.score}', style: AppText.display(15)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(niceDate(n.date), style: AppText.body(14, color: AppColors.textHi, weight: FontWeight.w700)),
                      Text('${n.hours} h · ${n.bedtime} → ${n.wake} · ${n.efficiency}% eff.', style: AppText.body(12)),
                    ],
                  ),
                ),
                if (n.note != null)
                  const Padding(
                    padding: EdgeInsets.only(right: 6),
                    child: Icon(Icons.flag_rounded, color: AppColors.amber, size: 20),
                  ),
                AnimatedRotation(
                  turns: _open ? 0.5 : 0,
                  duration: const Duration(milliseconds: 300),
                  child: const Icon(Icons.keyboard_arrow_down_rounded, color: AppColors.textLow),
                ),
              ],
            ),
            if (_open) ...[
              const SizedBox(height: 14),
              Row(children: [
                _cell('Deep', '${n.deepPct}%', kStageColors[3]),
                _cell('REM', '${n.remPct}%', kStageColors[1]),
                _cell('Latency', '${n.latencyMin} min', AppColors.lavender),
                _cell('Wake-ups', '${n.awakenings}', AppColors.amber),
              ]),
              const SizedBox(height: 12),
              Row(children: [
                _cell('Heart', '${n.heartRate} bpm', AppColors.coral),
                _cell('Range', '${n.hrMin}–${n.hrMax}', AppColors.coral),
                _cell('Breathing', '${n.respiration}/min', AppColors.sky),
                _cell('RDI', n.rdi.toStringAsFixed(1), rdiColor(n.rdi)),
              ]),
              const SizedBox(height: 12),
              Row(children: [
                _cell('Snoring', '${n.snoreMin} min', AppColors.lilac),
                _cell('Coughs', '${n.coughEvents}', AppColors.pink),
                _cell('Bed exits', '${n.bedExits}', AppColors.amber),
                _cell('Room', '${n.roomTemp}°C', AppColors.mint),
              ]),
              if (n.note != null) ...[
                const SizedBox(height: 12),
                _PdNoteBanner(n.note!),
              ],
            ],
          ],
        ),
      ),
    );
  }
}

class _PdSlider extends StatelessWidget {
  const _PdSlider({
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.divisions,
    required this.unit,
    required this.onChanged,
    this.decimals = 0,
  });

  final String label;
  final double value;
  final double min;
  final double max;
  final int divisions;
  final String unit;
  final int decimals;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Row(
            children: [
              Expanded(child: Text(label, style: AppText.body(12.5, color: AppColors.textHi))),
              Text('${value.toStringAsFixed(decimals)}$unit',
                  style: AppText.body(12.5, color: AppColors.lavender, weight: FontWeight.w700)),
            ],
          ),
        ),
        Slider(
          value: value.clamp(min, max).toDouble(),
          min: min,
          max: max,
          divisions: divisions,
          onChanged: onChanged,
        ),
      ],
    );
  }
}
