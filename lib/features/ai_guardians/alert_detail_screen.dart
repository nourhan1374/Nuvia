import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/providers.dart';
import '../../core/models/guardian.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/glass_card.dart';
import '../../core/widgets/motion.dart';
import '../../core/widgets/starfield_background.dart';
import '../../core/widgets/sensor_chart.dart';
import '../sleep_analytics/widgets/night_charts.dart';
import 'insights_screen.dart';

class AlertDetailScreen extends ConsumerWidget {
  const AlertDetailScreen({super.key, required this.alertId});
  final String alertId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final alerts = ref.watch(alertsProvider);
    final alert = alerts.where((a) => a.id == alertId).firstOrNull;
    if (alert == null) {
      return Scaffold(
        body: StarfieldBackground(
          child: Center(child: Text('This alert no longer exists', style: AppText.body(15))),
        ),
      );
    }
    final color = severityColor(alert.severity);
    final severityLabel = switch (alert.severity) {
      AlertSeverity.info => 'For your information',
      AlertSeverity.notice => 'Worth a look',
      AlertSeverity.attention => 'Needs attention',
    };
    final minY = (alert.series.reduce((a, b) => a < b ? a : b) - 3).floorToDouble();
    final maxY = (alert.series.reduce((a, b) => a > b ? a : b) + 3).ceilToDouble();

    return Scaffold(
      body: StarfieldBackground(
        intensity: 0.7,
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
            children: [
              Row(
                children: [
                  CircleIconButton(icon: Icons.arrow_back_rounded, onTap: () => context.pop()),
                  const Spacer(),
                  ChipTag(severityLabel, color: color, icon: Icons.circle),
                ],
              ),
              const SizedBox(height: 18),
              FadeSlideIn(
                child: Center(
                  child: RippleRings(
                    size: 150,
                    color: color,
                    child: Container(
                      width: 72,
                      height: 72,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: LinearGradient(colors: [color, color.withValues(alpha: 0.55)]),
                        boxShadow: [BoxShadow(color: color.withValues(alpha: 0.5), blurRadius: 30)],
                      ),
                      child: Icon(alert.type.icon, color: Colors.white, size: 34),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              FadeSlideIn(
                delay: stagger(1),
                child: Column(
                  children: [
                    Text(alert.type.label.toUpperCase(), style: AppText.label.copyWith(color: color)),
                    const SizedBox(height: 6),
                    Text(alert.title, textAlign: TextAlign.center, style: AppText.display(22, height: 1.25)),
                    const SizedBox(height: 6),
                    Text(relativeTime(alert.time), style: AppText.body(13)),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              FadeSlideIn(
                delay: stagger(2),
                child: GlassCard(child: Text(alert.summary, style: AppText.body(14.5, color: AppColors.textHi, height: 1.55))),
              ),
              const SectionHeader('What we saw'),
              FadeSlideIn(
                delay: stagger(3),
                child: GlassCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(width: 16, height: 8, decoration: BoxDecoration(color: AppColors.teal.withValues(alpha: 0.25), borderRadius: BorderRadius.circular(3))),
                          const SizedBox(width: 6),
                          Text('Your usual range', style: AppText.body(11.5)),
                          const SizedBox(width: 14),
                          Container(width: 16, height: 8, decoration: BoxDecoration(color: AppColors.coral.withValues(alpha: 0.3), borderRadius: BorderRadius.circular(3))),
                          const SizedBox(width: 6),
                          Text('Flagged window', style: AppText.body(11.5)),
                        ],
                      ),
                      const SizedBox(height: 12),
                      GrowingLineChart(
                        values: alert.series,
                        colors: [color, AppColors.lavender],
                        unit: alert.seriesUnit,
                        minY: minY < 0 ? 0 : minY,
                        maxY: maxY,
                        interval: ((maxY - minY) / 4).ceilToDouble().clamp(1, 100).toDouble(),
                        band: (alert.baselineLow, alert.baselineHigh),
                        highlight: (alert.highlightStart, alert.highlightEnd),
                        xLabel: (i) => hhmm(alert.time.add(Duration(minutes: i - alert.highlightStart))),
                      ),
                    ],
                  ),
                ),
              ),
              const SectionHeader('Supporting evidence'),
              for (var i = 0; i < alert.evidence.length; i++)
                FadeSlideIn(
                  delay: stagger(4 + i),
                  offset: const Offset(0.08, 0),
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _EvidenceRow(e: alert.evidence[i], color: color),
                  ),
                ),
              const SectionHeader('What this means'),
              const GlassCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _Point(
                      icon: Icons.check_circle_rounded,
                      color: AppColors.mint,
                      text: 'The mattress sensors recorded readings that are unusual compared with your own personal baseline.',
                    ),
                    _Point(
                      icon: Icons.cancel_rounded,
                      color: AppColors.coral,
                      text: 'This is not a diagnosis. It does not confirm an asthma attack, a nightmare or any condition.',
                    ),
                    _Point(
                      icon: Icons.medical_services_rounded,
                      color: AppColors.sky,
                      text: 'If this keeps happening or you feel unwell, share the report with your doctor.',
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 22),
              GradientButton(
                label: alert.reviewed ? 'Reviewed' : 'Mark as reviewed',
                icon: Icons.done_all_rounded,
                onPressed: alert.reviewed
                    ? null
                    : () {
                        ref.read(alertsProvider.notifier).markReviewed(alert.id);
                        showNuviaSnack(context, 'Alert marked as reviewed');
                        context.pop();
                      },
              ),
              const SizedBox(height: 12),
              OutlineButtonX(
                label: 'Share with my doctor',
                icon: Icons.ios_share_rounded,
                onPressed: () => showNuviaSnack(context, 'Sent to your doctor\'s dashboard'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EvidenceRow extends StatelessWidget {
  const _EvidenceRow({required this.e, required this.color});
  final Evidence e;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      padding: const EdgeInsets.all(14),
      radius: 18,
      child: Row(
        children: [
          Container(width: 4, height: 38, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(4))),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(e.label, style: AppText.body(14, color: AppColors.textHi, weight: FontWeight.w600)),
                Text(e.detail, style: AppText.body(12)),
                if (e.sensor.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  ChipTag(sensorLabel(e.sensor), color: _sensorColor(e.sensor)),
                ],
              ],
            ),
          ),
          Text(e.value, style: AppText.display(15, color: color)),
        ],
      ),
    );
  }
}

class _Point extends StatelessWidget {
  const _Point({required this.icon, required this.color, required this.text});
  final IconData icon;
  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 18),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: AppText.body(13.5, height: 1.45))),
        ],
      ),
    );
  }
}

Color _sensorColor(String name) {
  for (final k in kSensors) {
    if (k.part == name) return k.color;
  }
  return AppColors.lavender;
}
