import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/glass_card.dart';
import '../../core/widgets/motion.dart';
import '../../core/widgets/score_ring.dart';
import '../../core/widgets/starfield_background.dart';
import 'doctor_data.dart';
import 'doctor_widgets.dart';

/// Full sleep history of one patient who shared their data with the doctor.
class PatientHistoryScreen extends StatelessWidget {
  const PatientHistoryScreen({super.key, required this.patientId});
  final String patientId;

  void _back(BuildContext context) => context.canPop() ? context.pop() : context.go('/doctor');

  @override
  Widget build(BuildContext context) {
    final p = DoctorData.byId(patientId);
    final bottom = MediaQuery.paddingOf(context).bottom;

    if (p == null || !p.consented) {
      return StarfieldBackground(
        child: Scaffold(
          backgroundColor: Colors.transparent,
          body: SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CircleIconButton(icon: Icons.arrow_back_rounded, onTap: () => _back(context)),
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

    final last = p.lastNight!;
    return StarfieldBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: ListView(
          padding: EdgeInsets.zero,
          children: [
            // ── Header
            AuroraBackdrop(
              colors: const [AppColors.teal, AppColors.sky],
              height: 340,
              child: SafeArea(
                bottom: false,
                child: Stack(
                  children: [
                    Positioned(
                      left: 16,
                      top: 8,
                      child: CircleIconButton(icon: Icons.arrow_back_rounded, onTap: () => _back(context)),
                    ),
                    Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const SizedBox(height: 20),
                          RippleRings(
                            size: 128,
                            count: 2,
                            color: AppColors.lavender,
                            period: const Duration(seconds: 5),
                            child: Floating(
                              amplitude: 3,
                              period: const Duration(seconds: 6),
                              child: PatientAvatar(p, size: 76),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(p.name, style: AppText.display(24)),
                          Text('Age ${p.age} · ${p.sex}', style: AppText.body(13.5, color: Colors.white70)),
                          Text(p.condition, style: AppText.body(12.5, color: Colors.white60)),
                          const SizedBox(height: 10),
                          ModeBadge(p.modeId),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),

            Padding(
              padding: EdgeInsets.fromLTRB(20, 0, 20, bottom + 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // ── Overview
                  FadeSlideIn(
                    delay: stagger(0),
                    child: GlassCard(
                      child: Row(
                        children: [
                          ScoreRing(
                            value: p.avgScore / 100,
                            size: 116,
                            stroke: 10,
                            colors: [AppColors.score(p.avgScore), AppColors.sky],
                            centerBuilder: (_) => Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                AnimatedNumber(value: p.avgScore, style: AppText.display(30)),
                                Text('14-night avg', style: AppText.body(10.5)),
                              ],
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              children: [
                                Row(children: [
                                  Expanded(child: _Metric('Sleep', p.avgHours, 'h', AppColors.teal, decimals: 1)),
                                  Expanded(child: _Metric('Deep', p.avgDeep, '%', AppColors.violet)),
                                ]),
                                const SizedBox(height: 14),
                                Row(children: [
                                  Expanded(child: _Metric('REM', p.avgRem, '%', AppColors.lavender)),
                                  Expanded(child: _Metric('Wake-ups', p.avgAwakenings, '', AppColors.amber, decimals: 1)),
                                ]),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // ── Vitals from the mattress sensors
                  FadeSlideIn(
                    delay: stagger(1),
                    child: Row(
                      children: [
                        Expanded(child: _Vital(Icons.favorite_rounded, 'Heart', p.avgHeart, 'bpm', AppColors.adxl)),
                        const SizedBox(width: 10),
                        Expanded(child: _Vital(Icons.air_rounded, 'Breathing', p.avgResp, '/min', AppColors.sht)),
                        const SizedBox(width: 10),
                        Expanded(child: _Vital(Icons.graphic_eq_rounded, 'Snoring', p.avgSnore, '/night', AppColors.mic)),
                      ],
                    ),
                  ),

                  const SectionHeader('Sleep duration · last 14 nights'),
                  FadeSlideIn(
                    delay: stagger(2),
                    child: GlassCard(
                      padding: const EdgeInsets.fromLTRB(14, 16, 14, 10),
                      child: Column(
                        children: [
                          SleepHoursBars(nights: p.nights),
                          const SizedBox(height: 8),
                          const Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              _Legend(AppColors.teal, 'Goal met'),
                              _Legend(AppColors.sky, 'Slightly short'),
                              _Legend(AppColors.amber, 'Short'),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SectionHeader('Sleep score trend'),
                  FadeSlideIn(
                    delay: stagger(3),
                    child: GlassCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text('Last night', style: AppText.body(12.5)),
                              const Spacer(),
                              ChipTag('${last.score}', color: AppColors.score(last.score)),
                            ],
                          ),
                          const SizedBox(height: 10),
                          ScoreSpark(values: p.scoreSeries, color: AppColors.score(p.avgScore), height: 110, strokeWidth: 3),
                        ],
                      ),
                    ),
                  ),

                  SectionHeader('Night-by-night history',
                      action: p.flaggedCount > 0 ? '${p.flaggedCount} flagged' : null),
                  for (var i = 0; i < p.nights.length; i++)
                    FadeSlideIn(
                      delay: stagger(4 + (i < 6 ? i : 6)),
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: _NightTile(night: p.nights[i], initiallyOpen: i == 0),
                      ),
                    ),

                  const SizedBox(height: 10),
                  GradientButton(
                    label: 'Export report for patient file',
                    icon: Icons.ios_share_rounded,
                    onPressed: () => showNuviaSnack(context, 'Report for ${p.name} is ready'),
                  ),
                  const SizedBox(height: 14),
                  Center(
                    child: Text('Shared with consent · Estimated from mattress sensors · Not a medical device',
                        textAlign: TextAlign.center, style: AppText.body(11.5, color: AppColors.textLow)),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric(this.label, this.value, this.suffix, this.color, {this.decimals = 0});
  final String label, suffix;
  final double value;
  final Color color;
  final int decimals;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(width: 7, height: 7, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
            const SizedBox(width: 6),
            Text(label, style: AppText.body(11.5)),
          ],
        ),
        const SizedBox(height: 2),
        AnimatedNumber(value: value, decimals: decimals, suffix: suffix, style: AppText.display(20)),
      ],
    );
  }
}

class _Vital extends StatelessWidget {
  const _Vital(this.icon, this.label, this.value, this.unit, this.color);
  final IconData icon;
  final String label, unit;
  final double value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      padding: const EdgeInsets.all(12),
      radius: 20,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(height: 8),
          AnimatedNumber(value: value, style: AppText.display(20)),
          Text(unit, style: AppText.body(10.5, color: AppColors.textLow)),
          Text(label, style: AppText.body(11.5)),
        ],
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend(this.color, this.label);
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(width: 8, height: 8, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3))),
          const SizedBox(width: 5),
          Text(label, style: AppText.body(10.5, color: AppColors.textLow)),
        ],
      ),
    );
  }
}

/// One night: collapsed summary, tap to see the full sensor breakdown.
class _NightTile extends StatefulWidget {
  const _NightTile({required this.night, this.initiallyOpen = false});
  final PatientNight night;
  final bool initiallyOpen;

  @override
  State<_NightTile> createState() => _NightTileState();
}

class _NightTileState extends State<_NightTile> {
  late bool _open = widget.initiallyOpen;

  Widget _cell(String label, String value, Color color) => Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: AppText.body(11, color: AppColors.textLow)),
            const SizedBox(height: 2),
            Text(value, style: AppText.body(14, color: color, weight: FontWeight.w700)),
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
                      Text('${n.hours} h · ${n.bedtime} → ${n.wake}', style: AppText.body(12)),
                    ],
                  ),
                ),
                if (n.note != null) const Padding(padding: EdgeInsets.only(right: 6), child: Icon(Icons.flag_rounded, color: AppColors.amber, size: 20)),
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
                _cell('Deep sleep', '${n.deepPct}%', AppColors.violet),
                _cell('REM', '${n.remPct}%', AppColors.lavender),
                _cell('Wake-ups', '${n.awakenings}', AppColors.amber),
              ]),
              const SizedBox(height: 12),
              Row(children: [
                _cell('Heart rate', '${n.heartRate} bpm', AppColors.adxl),
                _cell('Breathing', '${n.respiration} /min', AppColors.sht),
                _cell('Snore / cough', '${n.snoreEvents} / ${n.coughEvents}', AppColors.mic),
              ]),
              if (n.note != null) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.amber.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.flag_rounded, color: AppColors.amber, size: 16),
                      const SizedBox(width: 8),
                      Expanded(child: Text(n.note!, style: AppText.body(12, color: AppColors.textHi))),
                    ],
                  ),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}
