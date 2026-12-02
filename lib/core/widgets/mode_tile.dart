import 'package:material_ui/material_ui.dart';

import '../models/sleep_mode.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import 'common.dart';
import 'glass_card.dart';

/// One selectable mode in a list (sign-up "Choose your mode" and the
/// Personalization "Change mode" page share it, so both look the same).
class ModeTile extends StatelessWidget {
  const ModeTile({
    super.key,
    required this.mode,
    required this.selected,
    required this.onTap,
    this.badge,
  });

  final SleepMode mode;
  final bool selected;
  final VoidCallback onTap;

  /// Optional small label next to the name, e.g. "Current".
  final String? badge;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: '${mode.name} mode. ${mode.tagline}${badge == null ? '' : '. $badge'}',
      child: GlassCard(
        onTap: onTap,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        radius: 22,
        borderColor: selected ? mode.colors.first.withValues(alpha: 0.9) : null,
        glow: selected ? mode.colors.first : null,
        child: Row(
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(shape: BoxShape.circle, gradient: mode.gradient),
              child: Icon(mode.icon, color: Colors.white, size: 22),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(mode.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.display(16)),
                      ),
                      if (badge != null) ...[
                        const SizedBox(width: 8),
                        ChipTag(badge!, color: AppColors.mint),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(mode.tagline, style: AppText.body(12, height: 1.35)),
                ],
              ),
            ),
            const SizedBox(width: 10),
            AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: selected ? AppColors.aurora : null,
                border: Border.all(color: selected ? Colors.transparent : AppColors.textLow),
              ),
              child: AnimatedScale(
                scale: selected ? 1 : 0,
                duration: const Duration(milliseconds: 250),
                curve: Curves.easeOutBack,
                child: const Icon(Icons.check_rounded, size: 16, color: Colors.white),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
