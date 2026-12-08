import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/models/guardian.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/glass_card.dart';

Color severityColor(AlertSeverity s) => switch (s) {
      AlertSeverity.info => AppColors.sky,
      AlertSeverity.notice => AppColors.amber,
      AlertSeverity.attention => AppColors.coral,
    };

String _severityLabel(AlertSeverity s) => switch (s) {
      AlertSeverity.info => 'For your information',
      AlertSeverity.notice => 'Worth a look',
      AlertSeverity.attention => 'Needs attention',
    };

/// Guardian events raised during the night. Each opens the alert with its
/// sensor evidence (AI module, `/alert/:id`).
class NightEventsCard extends StatelessWidget {
  const NightEventsCard({super.key, required this.alerts});
  final List<GuardianAlert> alerts;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      borderColor: AppColors.coral.withValues(alpha: 0.25),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text('Flagged this night', style: AppText.display(16))),
              ChipTag('${alerts.length}', color: AppColors.coral, icon: Icons.flag_rounded),
            ],
          ),
          Text('Patterns worth a look, not a diagnosis', style: AppText.body(11, color: AppColors.textLow)),
          const SizedBox(height: 10),
          for (final a in alerts) _EventTile(a),
        ],
      ),
    );
  }
}

class _EventTile extends StatelessWidget {
  const _EventTile(this.a);
  final GuardianAlert a;

  @override
  Widget build(BuildContext context) {
    final c = severityColor(a.severity);
    return Semantics(
      button: true,
      label: '${_severityLabel(a.severity)}: ${a.title} at ${hhmm(a.time)}. ${a.reviewed ? 'Reviewed.' : ''} Open details.',
      excludeSemantics: true,
      child: Pressable(
        onTap: () => context.push('/alert/${a.id}'),
        child: Container(
          margin: const EdgeInsets.only(top: 8),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.04),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.white.withValues(alpha: 0.07)),
          ),
          child: Row(
            children: [
              IconBubble(a.type.icon, color: c, size: 38),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(a.title, style: AppText.body(13, color: AppColors.textHi, weight: FontWeight.w700)),
                    const SizedBox(height: 2),
                    Text(
                      '${hhmm(a.time)} · ${a.type.label}${a.reviewed ? ' · reviewed' : ''}',
                      style: AppText.body(11.5, color: AppColors.textLow),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Container(width: 8, height: 8, decoration: BoxDecoration(color: c, shape: BoxShape.circle)),
              const SizedBox(width: 4),
              const Icon(Icons.chevron_right_rounded, color: AppColors.textLow),
            ],
          ),
        ),
      ),
    );
  }
}
