import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/providers.dart';
import '../../core/api/shared_reports.dart';
import '../../core/export/csv_export.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/glass_card.dart';
import '../../core/widgets/motion.dart';
import '../../core/widgets/starfield_background.dart';
import 'doctor_charts.dart';
import 'doctor_chat.dart';
import 'doctor_chat_screen.dart';
import 'doctor_data.dart';
import 'doctor_state.dart';
import 'doctor_widgets.dart';

/// The doctor's home: a practice dashboard covering every patient.
///
/// Five tabs: Overview (morning brief, assistant summary, KPIs, risk
/// stratification, cohort trends, priority list, cohort table, upcoming
/// visits) · Patients (search, filter, sort) · Alerts (triage and review) ·
/// Messages (secure chat inbox) · Schedule (visits, follow-ups to book,
/// pending consents).
class DoctorDashboardScreen extends ConsumerStatefulWidget {
  const DoctorDashboardScreen({super.key});

  @override
  ConsumerState<DoctorDashboardScreen> createState() => _DoctorDashboardScreenState();
}

class _DoctorDashboardScreenState extends ConsumerState<DoctorDashboardScreen> {
  static const _sortLabels = ['Risk', 'Sleep score', 'Name', 'Last sync'];
  static const _alertLevels = [AlertLevel.critical, AlertLevel.warning, AlertLevel.info];

  int _tab = 0; // 0 overview · 1 patients · 2 alerts · 3 messages · 4 schedule
  int _filter = 0; // patients: 0 all · 1 high risk · 2 with alerts · 3 pinned · 4 pending
  int _sort = 0; // index in _sortLabels
  int _alertView = 0; // 0 open · 1 reviewed
  int _alertLevel = 0; // 0 all · 1 critical · 2 warning · 3 info
  int _cohortMetric = 0; // 0 score · 1 sleep hours · 2 breathing index
  final _search = TextEditingController();
  final _chatSearch = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    _chatSearch.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(userProvider);
    final open = ref.watch(openAlertsProvider);
    final reviewed = ref.watch(reviewedAlertsProvider);
    final pinned = ref.watch(pinnedPatientsProvider);
    final overrides = ref.watch(visitOverridesProvider);
    final chats = ref.watch(chatProvider);
    final unreadMsgs = ref.watch(unreadMessagesProvider);
    final bottom = MediaQuery.paddingOf(context).bottom;

    final all = DoctorData.patients;
    final shared = all.where((p) => p.consented).toList();
    final pending = all.where((p) => !p.consented).toList();
    final visits = <(DoctorPatient, DateTime)>[
      for (final p in shared)
        if ((overrides[p.id] ?? p.nextVisit) != null) (p, (overrides[p.id] ?? p.nextVisit)!),
    ]..sort((a, b) => a.$2.compareTo(b.$2));
    final critical = open.where((a) => a.level == AlertLevel.critical).length;
    final visitsToday = visits.where((v) => _dayDiff(v.$2) == 0).length;
    final name = user.lastName.trim().isEmpty ? user.firstName.trim() : user.lastName.trim();

    return StarfieldBackground(
      showClouds: false,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          bottom: false,
          child: Column(
            children: [
              // ── Header
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
                child: Row(
                  children: [
                    Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(15),
                        gradient: const LinearGradient(colors: [Color(0xFF14B8A6), Color(0xFF3B82F6)]),
                        boxShadow: [
                          BoxShadow(
                              color: const Color(0xFF14B8A6).withValues(alpha: 0.4), blurRadius: 16, spreadRadius: -4),
                        ],
                      ),
                      child: const Icon(Icons.medical_services_rounded, color: Colors.white, size: 22),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('DOCTOR DASHBOARD', style: AppText.label.copyWith(color: AppColors.teal)),
                          Text(
                            name.isEmpty ? 'Welcome, doctor' : 'Dr. $name',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppText.display(20),
                          ),
                          Text(
                            '${niceDate(DateTime.now())} · ${shared.length} active patients',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppText.body(11.5, color: AppColors.textLow),
                          ),
                        ],
                      ),
                    ),
                    CircleIconButton(icon: Icons.person_rounded, onTap: () => context.push('/doctor/profile')),
                    const SizedBox(width: 8),
                    CircleIconButton(
                      icon: Icons.notifications_rounded,
                      badge: critical,
                      onTap: () => setState(() {
                        _tab = 2;
                        _alertView = 0;
                      }),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              DoctorTabs(
                labels: const ['Overview', 'Patients', 'Alerts', 'Messages', 'Schedule'],
                icons: const [
                  Icons.dashboard_rounded,
                  Icons.groups_rounded,
                  Icons.notifications_active_rounded,
                  Icons.forum_rounded,
                  Icons.event_rounded,
                ],
                counts: [0, 0, open.length, unreadMsgs, visitsToday],
                index: _tab,
                onChanged: (i) => setState(() => _tab = i),
              ),
              const SizedBox(height: 12),

              // ── Tab body
              Expanded(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 280),
                  child: ListView(
                    key: ValueKey(_tab),
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
                    children: switch (_tab) {
                      0 => _overview(shared, pending, open, visits, unreadMsgs),
                      1 => _patients(all, pinned, open),
                      2 => _alerts(open, reviewed),
                      3 => _messages(shared, chats),
                      _ => _schedule(visits, shared, pending),
                    },
                  ),
                ),
              ),

              // ── Pinned action bar
              Container(
                padding: EdgeInsets.fromLTRB(20, 12, 20, bottom + 12),
                decoration: BoxDecoration(
                  color: const Color(0xFF0E1630).withValues(alpha: 0.92),
                  border: Border(top: BorderSide(color: Colors.white.withValues(alpha: 0.08))),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: OutlineButtonX(
                        label: 'Invite patient',
                        icon: Icons.person_add_alt_1_rounded,
                        color: AppColors.teal,
                        onPressed: () => _showInviteSheet(context),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: GradientButton(
                        label: 'Messages',
                        icon: Icons.forum_rounded,
                        height: 52,
                        onPressed: () => setState(() => _tab = 3),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ───────────── Helpers ─────────────

  static int _dayDiff(DateTime d) {
    final now = DateTime.now();
    final base = DateTime(now.year, now.month, now.day);
    return (DateTime(d.year, d.month, d.day).difference(base).inHours / 24).round();
  }

  /// Average of [f] over every patient's nights between [fromDay] (inclusive)
  /// and [toDay] (exclusive) days ago.
  double _cohortAvg(List<DoctorPatient> ps, num Function(PatientNight) f, int fromDay, int toDay) {
    final keep = <PatientNight>[];
    for (final p in ps) {
      final newer = p.withinDays(fromDay).toSet();
      keep.addAll(p.withinDays(toDay).where((n) => !newer.contains(n)));
    }
    return DoctorPatient.avgOf(keep, f);
  }

  /// One cohort average per day for the last 14 days, oldest first.
  List<double> _cohortSeries(List<DoctorPatient> ps, num Function(PatientNight) f) {
    final out = <double>[];
    for (var d = 13; d >= 0; d--) {
      final day = dayAgo(d);
      final vals = <double>[
        for (final p in ps)
          for (final n in p.nights)
            if (n.date == day) f(n).toDouble(),
      ];
      if (vals.isEmpty) {
        out.add(out.isEmpty ? 0.0 : out.last);
      } else {
        out.add(vals.reduce((a, b) => a + b) / vals.length);
      }
    }
    return out;
  }

  static String _lc(String s) => s.isEmpty ? s : s[0].toLowerCase() + s.substring(1);

  void _review(DoctorAlert a) {
    ref.read(reviewedAlertsProvider.notifier).update((s) => {...s, a.id});
    showNuviaSnack(context, 'Marked as reviewed · ${a.patient.name}', icon: Icons.done_rounded);
  }

  // ───────────── Overview ─────────────

  List<Widget> _overview(
    List<DoctorPatient> shared,
    List<DoctorPatient> pending,
    List<DoctorAlert> open,
    List<(DoctorPatient, DateTime)> visits,
    int unreadMsgs,
  ) {
    final critical = open.where((a) => a.level == AlertLevel.critical).length;
    final counts = <RiskLevel, int>{
      for (final l in RiskLevel.values) l: shared.where((p) => p.risk == l).length,
    };
    final high = counts[RiskLevel.high] ?? 0;
    final synced = shared.where((p) => p.lastSyncHours < 24).length;
    final week = _cohortAvg(shared, (n) => n.score, 0, 7);
    final prevWeek = _cohortAvg(shared, (n) => n.score, 7, 14);
    final priority = [...shared]..sort((a, b) => b.riskScore.compareTo(a.riskScore));
    final today = visits.where((v) => _dayDiff(v.$2) == 0).length;
    final focus = priority.where((p) => p.risk != RiskLevel.low).take(3).toList();
    final criticalNames = <String>{
      for (final a in open)
        if (a.level == AlertLevel.critical) a.patient.name.split(' ').first,
    };
    final steps = <String>[
      if (criticalNames.isNotEmpty) 'Review critical alerts for ${criticalNames.join(' and ')}',
      if (unreadMsgs > 0) 'Reply to $unreadMsgs unread message${unreadMsgs == 1 ? '' : 's'}',
      if (today > 0) 'Prepare for $today visit${today == 1 ? '' : 's'} today',
      if (pending.isNotEmpty) 'Send a reminder to ${pending.length} patient${pending.length == 1 ? '' : 's'} waiting to consent',
    ];

    final String headline;
    if (critical > 0) {
      headline = '$critical critical alert${critical == 1 ? '' : 's'} overnight. Start with the priority list below.';
    } else if (open.isNotEmpty) {
      headline = '${open.length} alerts to review. No critical events overnight.';
    } else {
      headline = 'Quiet night. Every patient is within their usual range.';
    }

    final (String metricLabel, Color metricColor, int metricDecimals, List<ChartThreshold> metricLines) =
        switch (_cohortMetric) {
      1 => ('Average sleep (h)', AppColors.sky, 1, const [ChartThreshold(7, AppColors.mint, '7 h')]),
      2 => (
          'Breathing disturbances (/h)',
          AppColors.amber,
          1,
          const [ChartThreshold(5, AppColors.sky, 'Mild'), ChartThreshold(15, AppColors.amber, 'Moderate')],
        ),
      _ => ('Sleep score', AppColors.teal, 0, const [ChartThreshold(70, AppColors.mint, 'Good')]),
    };
    final metricValues = _cohortSeries(
      shared,
      switch (_cohortMetric) {
        1 => ((PatientNight n) => n.hours),
        2 => ((PatientNight n) => n.rdi),
        _ => ((PatientNight n) => n.score),
      },
    );
    final dayLabels = [for (var d = 13; d >= 0; d--) '${dayAgo(d).day}'];

    final reports = ref.watch(sharedReportsProvider);

    return [
      // Reports patients sent from their app
      if (reports.isNotEmpty) ...[
        FadeSlideIn(delay: stagger(0), child: _SharedReportsCard(reports)),
        const SizedBox(height: 14),
      ],
      // Morning brief
      FadeSlideIn(
        delay: stagger(0),
        child: GlassCard(
          gradient: LinearGradient(
            colors: [AppColors.teal.withValues(alpha: 0.22), AppColors.violet.withValues(alpha: 0.12)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const PulsingDot(color: AppColors.mint),
                  const SizedBox(width: 8),
                  Text('MORNING BRIEF', style: AppText.label.copyWith(color: AppColors.mint)),
                  const Spacer(),
                  Text(niceDate(DateTime.now()), style: AppText.body(11.5, color: AppColors.textLow)),
                ],
              ),
              const SizedBox(height: 10),
              Text(headline, style: AppText.display(16.5, height: 1.35)),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: _BriefStat('$synced/${shared.length}', 'synced', Icons.cloud_done_rounded, AppColors.sky),
                  ),
                  Expanded(child: _BriefStat('$critical', 'critical alerts', Icons.error_rounded, AppColors.coral)),
                  Expanded(
                    child: Pressable(
                      onTap: () => setState(() => _tab = 3),
                      child: _BriefStat('$unreadMsgs', 'unread messages', Icons.forum_rounded, AppColors.teal),
                    ),
                  ),
                  Expanded(child: _BriefStat('$today', 'visits today', Icons.event_rounded, AppColors.lavender)),
                ],
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 12),

      // Assistant summary
      FadeSlideIn(
        delay: stagger(1),
        child: GlassCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const CardTitle(
                'Assistant summary',
                icon: Icons.auto_awesome_rounded,
                subtitle: 'Generated from shared sensor data · always verify',
              ),
              if (focus.isEmpty)
                Text('No patient needs extra attention today.', style: AppText.body(13))
              else
                for (final p in focus)
                  Pressable(
                    onTap: () => openPatient(context, p),
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 8,
                            height: 8,
                            margin: const EdgeInsets.only(top: 6, right: 10),
                            decoration: BoxDecoration(color: p.risk.color, shape: BoxShape.circle),
                          ),
                          Expanded(
                            child: Text.rich(
                              TextSpan(
                                children: [
                                  TextSpan(
                                    text: '${p.name.split(' ').first}: ',
                                    style: AppText.body(13, color: AppColors.textHi, weight: FontWeight.w700),
                                  ),
                                  TextSpan(
                                    text: [for (final f in p.findings.take(2)) _lc(f.title)].join('; '),
                                    style: AppText.body(13, color: AppColors.textMid),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              if (steps.isNotEmpty) ...[
                const SizedBox(height: 4),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.lavender.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.lavender.withValues(alpha: 0.2)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('SUGGESTED NEXT STEPS', style: AppText.label.copyWith(color: AppColors.lavender)),
                      const SizedBox(height: 6),
                      for (var i = 0; i < steps.length; i++)
                        Padding(
                          padding: const EdgeInsets.only(top: 3),
                          child: Text('${i + 1}. ${steps[i]}', style: AppText.body(12.5, color: AppColors.textHi)),
                        ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      const SizedBox(height: 12),

      // KPIs
      FadeSlideIn(
        delay: stagger(1),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: KpiTile(
                    label: 'Active patients',
                    value: shared.length.toDouble(),
                    icon: Icons.groups_rounded,
                    color: AppColors.sky,
                    caption: '${pending.length} awaiting consent',
                    onTap: () => setState(() {
                      _tab = 1;
                      _filter = 0;
                    }),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: KpiTile(
                    label: 'High risk',
                    value: high.toDouble(),
                    icon: Icons.priority_high_rounded,
                    color: AppColors.coral,
                    caption: '${counts[RiskLevel.moderate] ?? 0} moderate',
                    onTap: () => setState(() {
                      _tab = 1;
                      _filter = 1;
                    }),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: KpiTile(
                    label: 'Open alerts',
                    value: open.length.toDouble(),
                    icon: Icons.notifications_active_rounded,
                    color: AppColors.amber,
                    caption: '$critical critical',
                    onTap: () => setState(() {
                      _tab = 2;
                      _alertView = 0;
                    }),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: KpiTile(
                    label: 'Cohort sleep score',
                    value: week,
                    icon: Icons.insights_rounded,
                    color: AppColors.teal,
                    caption: '7-night average',
                    delta: prevWeek == 0 ? null : week - prevWeek,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),

      // Risk stratification
      const SectionHeader('Risk stratification'),
      FadeSlideIn(
        delay: stagger(2),
        child: GlassCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              RiskBar(counts: counts, height: 14),
              const SizedBox(height: 12),
              Wrap(
                spacing: 16,
                runSpacing: 8,
                children: [
                  for (final l in RiskLevel.values) DoctorLegend(l.color, l.label, value: '${counts[l] ?? 0}'),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                "Risk combines last week's sleep score, breathing disturbances, alerts, trend and missing nights.",
                style: AppText.body(11.5, color: AppColors.textLow),
              ),
            ],
          ),
        ),
      ),

      // Cohort trend
      const SectionHeader('Cohort trend · 14 nights'),
      FadeSlideIn(
        delay: stagger(3),
        child: GlassCard(
          padding: const EdgeInsets.fromLTRB(14, 16, 14, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SegmentedPill(
                options: const ['Score', 'Sleep', 'Breathing'],
                index: _cohortMetric,
                height: 38,
                onChanged: (i) => setState(() => _cohortMetric = i),
              ),
              const SizedBox(height: 14),
              Text(metricLabel, style: AppText.body(12, color: AppColors.textHi, weight: FontWeight.w600)),
              const SizedBox(height: 8),
              TrendChart(
                key: ValueKey('cohort-$_cohortMetric'),
                series: [TrendSeries(metricLabel, metricValues, metricColor, fill: true)],
                labels: dayLabels,
                decimals: metricDecimals,
                thresholds: metricLines,
              ),
              const SizedBox(height: 6),
              Text('Average of all patients who recorded that night.',
                  style: AppText.body(11, color: AppColors.textLow)),
            ],
          ),
        ),
      ),

      // Priority list
      SectionHeader(
        'Priority patients',
        action: 'See all',
        onAction: () => setState(() {
          _tab = 1;
          _filter = 0;
          _sort = 0;
        }),
      ),
      for (var i = 0; i < priority.length && i < 4; i++)
        FadeSlideIn(
          delay: stagger(4 + i),
          child: Padding(padding: const EdgeInsets.only(bottom: 10), child: PatientRowTile(patient: priority[i])),
        ),

      // Cohort table
      const SectionHeader('Cohort at a glance'),
      GlassCard(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
        child: Column(
          children: [
            const _CohortRow.header(),
            for (final p in priority) _CohortRow(patient: p),
            const SizedBox(height: 8),
            Text('14-night averages · tap a row to open the patient',
                style: AppText.body(11, color: AppColors.textLow)),
          ],
        ),
      ),

      // Upcoming visits
      SectionHeader(
        'Upcoming visits',
        action: visits.isEmpty ? null : 'Schedule',
        onAction: () => setState(() => _tab = 4),
      ),
      if (visits.isEmpty)
        GlassCard(child: Text('No visits booked.', style: AppText.body(13.5)))
      else
        for (final v in visits.take(3))
          Padding(padding: const EdgeInsets.only(bottom: 10), child: _VisitTile(patient: v.$1, when: v.$2)),

      const SizedBox(height: 12),
      Center(
        child: Text(
          'You only see what each patient chooses to share.\nValues are estimated from mattress sensors · Not a medical device.',
          textAlign: TextAlign.center,
          style: AppText.body(11, color: AppColors.textLow),
        ),
      ),
    ];
  }

  // ───────────── Patients ─────────────

  List<Widget> _patients(List<DoctorPatient> all, Set<String> pinned, List<DoctorAlert> open) {
    final q = _search.text.trim().toLowerCase();
    final withAlerts = open.map((a) => a.patient.id).toSet();
    bool keep(DoctorPatient p) => switch (_filter) {
          1 => p.consented && p.risk == RiskLevel.high,
          2 => withAlerts.contains(p.id),
          3 => pinned.contains(p.id),
          4 => !p.consented,
          _ => true,
        };
    bool matches(DoctorPatient p) =>
        q.isEmpty ||
        p.name.toLowerCase().contains(q) ||
        p.condition.toLowerCase().contains(q) ||
        p.mrn.toLowerCase().contains(q);

    final shown = all.where((p) => keep(p) && matches(p)).toList()
      ..sort((a, b) {
        if (a.consented != b.consented) return a.consented ? -1 : 1;
        return switch (_sort) {
          1 => a.avgScore.compareTo(b.avgScore),
          2 => a.name.compareTo(b.name),
          3 => a.lastSyncHours.compareTo(b.lastSyncHours),
          _ => b.riskScore.compareTo(a.riskScore),
        };
      });

    final filters = [
      'All ${all.length}',
      'High risk ${all.where((p) => p.consented && p.risk == RiskLevel.high).length}',
      'With alerts ${withAlerts.length}',
      'Pinned ${pinned.length}',
      'Pending ${all.where((p) => !p.consented).length}',
    ];

    return [
      NuviaTextField(
        controller: _search,
        label: 'Search name, condition or MRN',
        icon: Icons.search_rounded,
        onChanged: (_) => setState(() {}),
      ),
      const SizedBox(height: 12),
      SizedBox(
        height: 36,
        child: ListView(
          scrollDirection: Axis.horizontal,
          children: [
            for (var i = 0; i < filters.length; i++)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: FilterPill(
                  label: filters[i],
                  selected: _filter == i,
                  color: i == 1 ? AppColors.coral : null,
                  onTap: () => setState(() => _filter = i),
                ),
              ),
          ],
        ),
      ),
      const SizedBox(height: 10),
      Row(
        children: [
          Text('${shown.length} patient${shown.length == 1 ? '' : 's'}',
              style: AppText.body(12.5, color: AppColors.textLow)),
          const Spacer(),
          PopupMenuButton<int>(
            initialValue: _sort,
            color: AppColors.surfaceHi,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            onSelected: (v) => setState(() => _sort = v),
            itemBuilder: (context) => [
              for (var i = 0; i < _sortLabels.length; i++)
                PopupMenuItem<int>(
                  value: i,
                  child: Text(_sortLabels[i], style: AppText.body(13, color: AppColors.textHi)),
                ),
            ],
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.sort_rounded, size: 16, color: AppColors.lavender),
                  const SizedBox(width: 4),
                  Text('Sort: ${_sortLabels[_sort]}',
                      style: AppText.body(12.5, color: AppColors.lavender, weight: FontWeight.w700)),
                ],
              ),
            ),
          ),
        ],
      ),
      const SizedBox(height: 8),
      if (shown.isEmpty)
        GlassCard(child: Text('No patients match.', style: AppText.body(13.5)))
      else
        for (var i = 0; i < shown.length; i++)
          FadeSlideIn(
            delay: stagger(i < 8 ? i : 8),
            child: Padding(padding: const EdgeInsets.only(bottom: 10), child: PatientRowTile(patient: shown[i])),
          ),
    ];
  }

  // ───────────── Alerts ─────────────

  List<Widget> _alerts(List<DoctorAlert> open, Set<String> reviewed) {
    final done = <DoctorAlert>[
      for (final a in ref.watch(allAlertsProvider))
        if (reviewed.contains(a.id)) a,
    ];
    final base = _alertView == 0 ? open : done;
    final AlertLevel? level = _alertLevel == 0 ? null : _alertLevels[_alertLevel - 1];
    final shown = level == null ? base : base.where((a) => a.level == level).toList();
    int countOf(AlertLevel l) => base.where((a) => a.level == l).length;

    return [
      SegmentedPill(
        options: ['Open (${open.length})', 'Reviewed (${done.length})'],
        index: _alertView,
        height: 40,
        onChanged: (i) => setState(() => _alertView = i),
      ),
      const SizedBox(height: 12),
      SizedBox(
        height: 36,
        child: ListView(
          scrollDirection: Axis.horizontal,
          children: [
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: FilterPill(
                label: 'All ${base.length}',
                selected: _alertLevel == 0,
                onTap: () => setState(() => _alertLevel = 0),
              ),
            ),
            for (var i = 0; i < _alertLevels.length; i++)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: FilterPill(
                  label: '${_alertLevels[i].label} ${countOf(_alertLevels[i])}',
                  color: _alertLevels[i].color,
                  selected: _alertLevel == i + 1,
                  onTap: () => setState(() => _alertLevel = i + 1),
                ),
              ),
          ],
        ),
      ),
      if (_alertView == 0 && shown.isNotEmpty)
        Align(
          alignment: Alignment.centerRight,
          child: Pressable(
            onTap: () {
              final ids = shown.map((a) => a.id).toList();
              ref.read(reviewedAlertsProvider.notifier).update((s) => {...s, ...ids});
              showNuviaSnack(context, '${ids.length} alerts marked as reviewed', icon: Icons.done_all_rounded);
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text('Mark all shown as reviewed',
                  style: AppText.body(12.5, color: AppColors.lavender, weight: FontWeight.w700)),
            ),
          ),
        )
      else
        const SizedBox(height: 12),
      if (shown.isEmpty)
        GlassCard(
          child: Row(
            children: [
              const IconBubble(Icons.done_all_rounded, color: AppColors.mint),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  _alertView == 0 ? 'Nothing to review. You are all caught up.' : 'No reviewed alerts yet.',
                  style: AppText.body(13.5),
                ),
              ),
            ],
          ),
        )
      else
        for (var i = 0; i < shown.length; i++)
          FadeSlideIn(
            delay: stagger(i < 8 ? i : 8),
            child: Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: DoctorAlertTile(
                alert: shown[i],
                onReview: _alertView == 0 ? () => _review(shown[i]) : null,
              ),
            ),
          ),
    ];
  }

  // ───────────── Messages ─────────────

  List<Widget> _messages(List<DoctorPatient> shared, Map<String, ChatThread> chats) {
    final q = _chatSearch.text.trim().toLowerCase();
    final unread = chats.values.fold<int>(0, (a, t) => a + t.unread);
    bool matches(DoctorPatient p) =>
        q.isEmpty ||
        p.name.toLowerCase().contains(q) ||
        (chats[p.id]?.messages.any((m) => m.text.toLowerCase().contains(q)) ?? false);
    final list = shared.where(matches).toList()
      ..sort((a, b) {
        final ta = chats[a.id]?.last?.time;
        final tb = chats[b.id]?.last?.time;
        if (ta == null && tb == null) return a.name.compareTo(b.name);
        if (ta == null) return 1;
        if (tb == null) return -1;
        return tb.compareTo(ta);
      });

    return [
      NuviaTextField(
        controller: _chatSearch,
        label: 'Search patients or messages',
        icon: Icons.search_rounded,
        onChanged: (_) => setState(() {}),
      ),
      const SizedBox(height: 12),
      Row(
        children: [
          const Icon(Icons.lock_rounded, size: 14, color: AppColors.mint),
          const SizedBox(width: 6),
          Expanded(
            child: Text('Secure messaging · only you and each patient can read a conversation',
                style: AppText.body(11.5, color: AppColors.textLow)),
          ),
          if (unread > 0) ChipTag('$unread unread', color: AppColors.sky),
        ],
      ),
      const SizedBox(height: 12),
      if (list.isEmpty)
        GlassCard(child: Text('No conversations match.', style: AppText.body(13.5)))
      else
        for (var i = 0; i < list.length; i++)
          FadeSlideIn(
            delay: stagger(i < 8 ? i : 8),
            child: Padding(padding: const EdgeInsets.only(bottom: 10), child: ConversationTile(patient: list[i])),
          ),
    ];
  }

  // ───────────── Schedule ─────────────

  List<Widget> _schedule(
    List<(DoctorPatient, DateTime)> visits,
    List<DoctorPatient> shared,
    List<DoctorPatient> pending,
  ) {
    final booked = visits.map((v) => v.$1.id).toSet();
    final unbooked = shared.where((p) => !booked.contains(p.id)).toList();
    final today = visits.where((v) => _dayDiff(v.$2) == 0).toList();
    final week = visits.where((v) => _dayDiff(v.$2) > 0 && _dayDiff(v.$2) < 7).toList();
    final later = visits.where((v) => _dayDiff(v.$2) >= 7).toList();

    List<Widget> group(String title, List<(DoctorPatient, DateTime)> list) => [
          SectionHeader(title),
          for (final v in list)
            Padding(padding: const EdgeInsets.only(bottom: 10), child: _VisitTile(patient: v.$1, when: v.$2)),
        ];

    return [
      _WeekStrip(visits: visits),
      if (visits.isEmpty) ...[
        const SizedBox(height: 16),
        GlassCard(child: Text('No visits booked.', style: AppText.body(13.5))),
      ],
      if (today.isNotEmpty) ...group('Today', today),
      if (week.isNotEmpty) ...group('This week', week),
      if (later.isNotEmpty) ...group('Later', later),
      if (unbooked.isNotEmpty) ...[
        const SectionHeader('No follow-up booked'),
        for (final p in unbooked)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: GlassCard(
              padding: const EdgeInsets.all(14),
              radius: 20,
              onTap: () => openPatient(context, p),
              child: Row(
                children: [
                  PatientAvatar(p, size: 40),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(p.name, style: AppText.body(14, color: AppColors.textHi, weight: FontWeight.w700)),
                        const SizedBox(height: 4),
                        RiskChip(p.risk),
                      ],
                    ),
                  ),
                  Pressable(
                    onTap: () => bookFollowUp(context, ref, p),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        gradient: AppColors.aurora,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.event_available_rounded, size: 15, color: Colors.white),
                          const SizedBox(width: 5),
                          Text('Book', style: AppText.body(12.5, color: Colors.white, weight: FontWeight.w700)),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
      if (pending.isNotEmpty) ...[
        const SectionHeader('Waiting for consent'),
        for (final p in pending)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: GlassCard(
              padding: const EdgeInsets.all(14),
              radius: 20,
              child: Row(
                children: [
                  PatientAvatar(p, size: 40),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(p.name, style: AppText.body(14, color: AppColors.textHi, weight: FontWeight.w700)),
                        Text('Invited ${p.invitedDaysAgo} days ago', style: AppText.body(12)),
                      ],
                    ),
                  ),
                  Pressable(
                    onTap: () => showNuviaSnack(context, 'Reminder sent to ${p.name}'),
                    child: Padding(
                      padding: const EdgeInsets.all(6),
                      child: Text('Resend',
                          style: AppText.body(12.5, color: AppColors.lavender, weight: FontWeight.w700)),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    ];
  }
}

// ───────────────────────── Private building blocks ─────────────────────────

class _BriefStat extends StatelessWidget {
  const _BriefStat(this.value, this.label, this.icon, this.color);
  final String value;
  final String label;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 16, color: color),
        const SizedBox(height: 4),
        Text(value, style: AppText.display(18)),
        Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.body(11, color: AppColors.textLow)),
      ],
    );
  }
}

/// One row of the cohort table (or its header).
class _CohortRow extends StatelessWidget {
  const _CohortRow({required DoctorPatient this.patient});
  const _CohortRow.header() : patient = null;
  final DoctorPatient? patient;

  Widget _cell(String text, {Color color = AppColors.textHi, bool bold = true}) => Expanded(
        flex: 2,
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: AppText.body(12.5, color: color, weight: bold ? FontWeight.w700 : FontWeight.w500),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final p = patient;
    if (p == null) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Row(
          children: [
            Expanded(flex: 4, child: Text('Patient', style: AppText.body(11, color: AppColors.textLow))),
            for (final h in ['Score', 'Sleep', 'RDI', 'HR'])
              Expanded(
                flex: 2,
                child: Text(h, textAlign: TextAlign.center, style: AppText.body(11, color: AppColors.textLow)),
              ),
          ],
        ),
      );
    }
    return Pressable(
      onTap: () => openPatient(context, p),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 9),
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: Colors.white.withValues(alpha: 0.06))),
        ),
        child: Row(
          children: [
            Expanded(
              flex: 4,
              child: Row(
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(color: p.risk.color, shape: BoxShape.circle),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      p.name.split(' ').first,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.body(13, color: AppColors.textHi, weight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ),
            _cell(p.avgScore.round().toString(), color: AppColors.score(p.avgScore)),
            _cell(p.avgHours.toStringAsFixed(1), bold: false),
            _cell(p.avgRdi.toStringAsFixed(1), color: rdiColor(p.avgRdi)),
            _cell(p.avgHeart.round().toString(), bold: false),
          ],
        ),
      ),
    );
  }
}

class _VisitTile extends StatelessWidget {
  const _VisitTile({required this.patient, required this.when});
  final DoctorPatient patient;
  final DateTime when;

  @override
  Widget build(BuildContext context) {
    final p = patient;
    final time = '${when.hour.toString().padLeft(2, '0')}:${when.minute.toString().padLeft(2, '0')}';
    final day = visitLabel(when).split(' · ').first;
    return GlassCard(
      padding: const EdgeInsets.all(12),
      radius: 20,
      onTap: () => openPatient(context, p),
      child: Row(
        children: [
          Container(
            width: 64,
            padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: BoxDecoration(
              color: AppColors.lavender.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.lavender.withValues(alpha: 0.25)),
            ),
            child: Column(
              children: [
                Text(time, style: AppText.display(15)),
                Text(
                  day.length > 9 ? shortDate(when) : day,
                  maxLines: 1,
                  style: AppText.body(11, color: AppColors.textLow),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(p.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.body(14, color: AppColors.textHi, weight: FontWeight.w700)),
                Text(p.condition, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.body(12)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          RiskChip(p.risk, compact: true),
        ],
      ),
    );
  }
}

/// The next seven days with a dot for each booked visit.
class _WeekStrip extends StatelessWidget {
  const _WeekStrip({required this.visits});
  final List<(DoctorPatient, DateTime)> visits;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
      child: Row(
        children: [
          for (var d = 0; d < 7; d++)
            Expanded(
              child: Builder(builder: (context) {
                final day = dayAgo(-d);
                final n = visits.where((v) => v.$2.year == day.year && v.$2.month == day.month && v.$2.day == day.day).length;
                final isToday = d == 0;
                return Container(
                  margin: const EdgeInsets.symmetric(horizontal: 2),
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  decoration: BoxDecoration(
                    gradient: isToday ? AppColors.aurora : null,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Column(
                    children: [
                      Text(weekdayShort[day.weekday - 1],
                          style: AppText.body(11, color: isToday ? Colors.white : AppColors.textLow)),
                      const SizedBox(height: 2),
                      Text('${day.day}', style: AppText.display(15)),
                      const SizedBox(height: 4),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          for (var k = 0; k < n && k < 3; k++)
                            Container(
                              width: 5,
                              height: 5,
                              margin: const EdgeInsets.symmetric(horizontal: 1.5),
                              decoration: BoxDecoration(
                                color: isToday ? Colors.white : AppColors.teal,
                                shape: BoxShape.circle,
                              ),
                            ),
                          if (n == 0) const SizedBox(height: 5),
                        ],
                      ),
                    ],
                  ),
                );
              }),
            ),
        ],
      ),
    );
  }
}

void _showInviteSheet(BuildContext context) {
  const code = 'NUV-4821-DR';
  showModalBottomSheet<void>(
    context: context,
    backgroundColor: AppColors.bgTop,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    builder: (sheet) => SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 14, 22, 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(2)),
              ),
            ),
            const SizedBox(height: 18),
            Text('Invite a patient', style: AppText.display(20)),
            const SizedBox(height: 6),
            Text(
              'The patient enters this code in NUVIA and chooses what to share with you. '
              'They can stop sharing at any time.',
              style: AppText.body(13),
            ),
            const SizedBox(height: 16),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 16),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: AppColors.teal.withValues(alpha: 0.4)),
              ),
              child: Text(code, style: AppText.display(24, spacing: 3)),
            ),
            const SizedBox(height: 14),
            const Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ChipTag('Sleep reports', color: AppColors.teal),
                ChipTag('Vitals', color: AppColors.coral),
                ChipTag('Sound events', color: AppColors.lilac),
                ChipTag('Alerts', color: AppColors.amber),
              ],
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: OutlineButtonX(
                    label: 'Copy code',
                    icon: Icons.copy_rounded,
                    color: AppColors.teal,
                    onPressed: () {
                      Clipboard.setData(const ClipboardData(text: code));
                      Navigator.pop(sheet);
                      showNuviaSnack(context, 'Invite code copied');
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: GradientButton(
                    label: 'Send SMS',
                    icon: Icons.sms_rounded,
                    height: 54,
                    onPressed: () {
                      Navigator.pop(sheet);
                      showNuviaSnack(context, 'Invite sent by SMS');
                    },
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

/// Reports sleepers sent with "Send to doctor". Tap one to open its data.
class _SharedReportsCard extends ConsumerWidget {
  const _SharedReportsCard(this.reports);
  final List<SharedReport> reports;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unread = reports.where((r) => !r.opened).length;
    String two(int n) => n.toString().padLeft(2, '0');
    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            const IconBubble(Icons.inbox_rounded, color: AppColors.sky, size: 34),
            const SizedBox(width: 10),
            Expanded(child: Text('Reports from patients', style: AppText.display(16))),
            if (unread > 0) ChipTag('$unread new', color: AppColors.sky),
          ]),
          const SizedBox(height: 8),
          for (final r in reports.take(5))
            InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () {
                ref.read(sharedReportsProvider.notifier).markOpened(r.id);
                showCsvSheet(context, fileName: r.fileName, csv: r.csv);
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                child: Row(children: [
                  Icon(r.opened ? Icons.description_outlined : Icons.description_rounded,
                      color: r.opened ? AppColors.textLow : AppColors.sky, size: 22),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(r.patientName,
                          style: AppText.body(14, color: AppColors.textHi, weight: r.opened ? FontWeight.w500 : FontWeight.w700)),
                      Text(
                        '${r.rangeLabel}: score ${r.summary.avgScore}, ${r.summary.sleepLabel} asleep, '
                        '${r.summary.avgHeartRate} bpm, ${r.summary.avgBreathing} breaths/min',
                        style: AppText.body(12),
                      ),
                    ]),
                  ),
                  Text('${two(r.sentAt.hour)}:${two(r.sentAt.minute)}', style: AppText.body(12)),
                  const Icon(Icons.chevron_right_rounded, color: AppColors.textLow),
                ]),
              ),
            ),
        ],
      ),
    );
  }
}
