import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/glass_card.dart';
import '../../core/widgets/motion.dart';
import '../../core/widgets/starfield_background.dart';
import 'doctor_data.dart';
import 'doctor_widgets.dart';

/// Full-screen dashboard opened when the user activates Doctor mode.
class DoctorDashboardScreen extends ConsumerStatefulWidget {
  const DoctorDashboardScreen({super.key});

  @override
  ConsumerState<DoctorDashboardScreen> createState() => _DoctorDashboardScreenState();
}

/// Doctor layout (deliberately unlike the patient modes): a compact clinical
/// header, three tabs (Overview · Patients · Alerts) and a pinned action bar,
/// instead of the long scrolling hub the other modes use.
class _DoctorDashboardScreenState extends ConsumerState<DoctorDashboardScreen> {
  int _tab = 0; // 0 overview · 1 patients · 2 alerts
  int _filter = 0; // patients tab: 0 all · 1 need review
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(userProvider);
    final unread = ref.watch(unreadAlertsProvider);
    final all = DoctorData.patients;
    final shared = all.where((p) => p.consented).toList();
    final review = shared.where((p) => p.recentAlerts > 0).toList();
    final bottom = MediaQuery.paddingOf(context).bottom;
    final name = user.lastName.trim().isEmpty ? user.firstName.trim() : user.lastName.trim();

    final cohort = <double>[
      for (var i = 13; i >= 0; i--) shared.fold<double>(0, (a, p) => a + p.nights[i].score) / shared.length,
    ];
    final cohortAvg = cohort.reduce((a, b) => a + b) / cohort.length;

    final flagged = <(DoctorPatient, PatientNight)>[
      for (final p in shared)
        for (final n in p.nights.take(7))
          if (n.note != null) (p, n),
    ];

    return StarfieldBackground(
      showClouds: false,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          bottom: false,
          child: Column(
            children: [
              // ── Compact clinical header
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
                child: Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        gradient: const LinearGradient(colors: [Color(0xFF14B8A6), Color(0xFF3B82F6)]),
                      ),
                      child: const Icon(Icons.medical_services_rounded, color: Colors.white, size: 22),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('DOCTOR MODE', style: AppText.label.copyWith(color: AppColors.teal)),
                          Text(name.isEmpty ? 'Welcome, doctor' : 'Dr. $name', style: AppText.display(20)),
                        ],
                      ),
                    ),
                    CircleIconButton(icon: Icons.person_rounded, onTap: () => context.push('/profile')),
                    const SizedBox(width: 8),
                    CircleIconButton(
                      icon: Icons.notifications_rounded,
                      badge: unread,
                      onTap: () => context.push('/notifications'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: SegmentedPill(
                  options: ['Overview', 'Patients', 'Alerts${flagged.isEmpty ? '' : ' (${flagged.length})'}'],
                  index: _tab,
                  onChanged: (i) => setState(() => _tab = i),
                ),
              ),
              const SizedBox(height: 14),

              // ── Tab body
              Expanded(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 280),
                  child: ListView(
                    key: ValueKey(_tab),
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                    children: switch (_tab) {
                      0 => _overview(shared, all, review, cohort, cohortAvg),
                      1 => _patients(all, review),
                      _ => _alerts(flagged),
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
                        onPressed: () => showNuviaSnack(context, 'Invite link copied — patients choose what to share'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: GradientButton(
                        label: 'My sleep',
                        icon: Icons.bedtime_rounded,
                        height: 52,
                        onPressed: () {
                          ref.read(activeModeIdProvider.notifier).state = 'standard';
                          context.go('/home');
                        },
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

  // ───────────── Overview ─────────────
  List<Widget> _overview(List<DoctorPatient> shared, List<DoctorPatient> all, List<DoctorPatient> review,
      List<double> cohort, double cohortAvg) {
    return [
      GridView.count(
        crossAxisCount: 2,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        childAspectRatio: 1.55,
        children: [
          _StatTile('Patients', shared.length.toDouble(), Icons.groups_rounded, AppColors.sky),
          _StatTile('Need review', review.length.toDouble(), Icons.flag_rounded, AppColors.amber),
          _StatTile('Pending consent', (all.length - shared.length).toDouble(), Icons.hourglass_top_rounded, AppColors.lavender),
          _StatTile('Avg score', cohortAvg, Icons.insights_rounded, AppColors.teal),
        ],
      ),
      const SectionHeader('Cohort sleep score · 14 nights'),
      GlassCard(child: ScoreSpark(values: cohort, color: AppColors.teal, height: 110, strokeWidth: 3)),
      if (review.isNotEmpty) ...[
        const SectionHeader('Needs your attention'),
        for (final p in review.take(3))
          Padding(padding: const EdgeInsets.only(bottom: 10), child: PatientRowTile(patient: p)),
      ],
      const SizedBox(height: 8),
      Center(
        child: Text('You only see what each patient chooses to share · Not a medical device',
            textAlign: TextAlign.center, style: AppText.body(11.5, color: AppColors.textLow)),
      ),
    ];
  }

  // ───────────── Patients ─────────────
  List<Widget> _patients(List<DoctorPatient> all, List<DoctorPatient> review) {
    final q = _search.text.trim().toLowerCase();
    final base = _filter == 0 ? all : review;
    final shown = q.isEmpty ? base : base.where((p) => p.name.toLowerCase().contains(q)).toList();
    return [
      NuviaTextField(
        controller: _search,
        label: 'Search patients',
        icon: Icons.search_rounded,
        onChanged: (_) => setState(() {}),
      ),
      const SizedBox(height: 12),
      SegmentedPill(
        options: const ['All patients', 'Need review'],
        index: _filter,
        height: 38,
        onChanged: (i) => setState(() => _filter = i),
      ),
      const SizedBox(height: 14),
      if (shown.isEmpty)
        GlassCard(child: Text('No patients match.', style: AppText.body(13.5)))
      else
        for (final p in shown)
          Padding(padding: const EdgeInsets.only(bottom: 10), child: PatientRowTile(patient: p)),
    ];
  }

  // ───────────── Alerts ─────────────
  List<Widget> _alerts(List<(DoctorPatient, PatientNight)> flagged) {
    if (flagged.isEmpty) {
      return [GlassCard(child: Text('No alerts need your review.', style: AppText.body(13.5)))];
    }
    return [
      for (final (p, n) in flagged)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: GlassCard(
            onTap: () => openPatient(context, p),
            child: Row(
              children: [
                const IconBubble(Icons.air_rounded, color: AppColors.amber),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${p.name} · ${p.age}',
                          style: AppText.body(14, color: AppColors.textHi, weight: FontWeight.w700)),
                      Text('${niceDate(n.date)} · ${n.note}',
                          maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.body(12)),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right_rounded, color: AppColors.textLow),
              ],
            ),
          ),
        ),
    ];
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile(this.label, this.value, this.icon, this.color);
  final String label;
  final double value;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      padding: const EdgeInsets.all(14),
      radius: 20,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(height: 10),
          AnimatedNumber(value: value, style: AppText.display(26)),
          Text(label, style: AppText.body(11.5)),
        ],
      ),
    );
  }
}
