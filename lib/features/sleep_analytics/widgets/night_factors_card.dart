import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/glass_card.dart';
import '../data/night_analytics.dart';

Color factorColor(FactorLevel l) => switch (l) {
      FactorLevel.good => AppColors.mint,
      FactorLevel.fair => AppColors.amber,
      FactorLevel.poor => AppColors.coral,
    };

IconData _iconFor(String id) => switch (id) {
      'duration' => Icons.bedtime_rounded,
      'latency' => Icons.hourglass_bottom_rounded,
      'efficiency' => Icons.speed_rounded,
      'wakeups' => Icons.notifications_active_rounded,
      'bedtime' => Icons.schedule_rounded,
      'temperature' => Icons.thermostat_rounded,
      'humidity' => Icons.water_drop_rounded,
      'air' => Icons.air_rounded,
      'caffeine' => Icons.local_cafe_rounded,
      'stress' => Icons.self_improvement_rounded,
      'screens' => Icons.smartphone_rounded,
      'exercise' => Icons.directions_run_rounded,
      _ => Icons.circle,
    };

/// "What may have shaped this night": habits, schedule and bedroom
/// conditions, worst first. Shows the first few and expands on tap.
class NightFactorsCard extends StatefulWidget {
  const NightFactorsCard({super.key, required this.factors, required this.hasJournal});
  final List<NightFactor> factors;
  final bool hasJournal;

  @override
  State<NightFactorsCard> createState() => _NightFactorsCardState();
}

class _NightFactorsCardState extends State<NightFactorsCard> {
  static const _collapsed = 4;
  bool _all = false;

  @override
  Widget build(BuildContext context) {
    final f = widget.factors;
    final shown = _all ? f : f.take(_collapsed).toList();
    final toWatch = f.where((x) => x.level != FactorLevel.good).length;
    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text('What may have shaped this night', style: AppText.display(16))),
              ChipTag(
                toWatch == 0 ? 'All good' : '$toWatch to watch',
                color: toWatch == 0 ? AppColors.mint : AppColors.amber,
              ),
            ],
          ),
          Text('Possible associations, not causes', style: AppText.body(11, color: AppColors.textLow)),
          const SizedBox(height: 12),
          AnimatedSize(
            duration: const Duration(milliseconds: 350),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: Column(children: [for (final x in shown) _FactorRow(x)]),
          ),
          if (f.length > _collapsed)
            Center(
              child: TextButton.icon(
                onPressed: () => setState(() => _all = !_all),
                icon: AnimatedRotation(
                  turns: _all ? 0.5 : 0,
                  duration: const Duration(milliseconds: 300),
                  child: const Icon(Icons.expand_more_rounded, color: AppColors.lavender, size: 20),
                ),
                label: Text(
                  _all ? 'Show less' : 'Show all ${f.length}',
                  style: AppText.body(12.5, color: AppColors.lavender, weight: FontWeight.w700),
                ),
              ),
            ),
          if (!widget.hasJournal) ...[
            const SizedBox(height: 4),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.edit_note_rounded, size: 16, color: AppColors.textLow),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Log caffeine, stress and screen time in AI → Journal to see them here too.',
                    style: AppText.body(11.5, color: AppColors.textLow, height: 1.35),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _FactorRow extends StatelessWidget {
  const _FactorRow(this.f);
  final NightFactor f;

  @override
  Widget build(BuildContext context) {
    final c = factorColor(f.level);
    final levelWord = switch (f.level) {
      FactorLevel.good => 'good',
      FactorLevel.fair => 'fair',
      FactorLevel.poor => 'worth watching',
    };
    return Semantics(
      label: '${f.title}: ${f.value}, $levelWord. ${f.note}',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(
          children: [
            IconBubble(_iconFor(f.id), color: c, size: 36),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          f.title,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.body(13, color: AppColors.textHi, weight: FontWeight.w700),
                        ),
                      ),
                      if (f.logged) ...[
                        const SizedBox(width: 6),
                        Text('LOGGED', style: AppText.label.copyWith(fontSize: 9.5)),
                      ],
                    ],
                  ),
                  Text(f.note, style: AppText.body(11.5, height: 1.3)),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(f.value, style: AppText.display(13.5)),
                const SizedBox(height: 3),
                Container(width: 22, height: 4, decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(2))),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
