import 'package:material_ui/material_ui.dart';

import '../../../core/models/sleep_mode.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/glass_card.dart';
import '../../../core/widgets/motion.dart';

/// Gradient card for the mode that is currently on (top of the Modes tab).
///
/// Layout: status row (Active badge + chevron) → name and tagline beside the
/// mode icon → goal / bedtime / wake pills. The height follows the content, so
/// pills that wrap onto a second line or a larger system font never overflow;
/// padding, icon and title size follow the available width.
class ActiveModeCard extends StatelessWidget {
  const ActiveModeCard({
    super.key,
    required this.mode,
    required this.goalHours,
    required this.bedtime,
    required this.wake,
    required this.onTap,
  });

  final SleepMode mode;
  final double goalHours;
  final String bedtime;
  final String wake;
  final VoidCallback onTap;

  static const _radius = 24.0;

  @override
  Widget build(BuildContext context) {
    final goal = goalHours.toStringAsFixed(goalHours % 1 == 0 ? 0 : 1);
    return Semantics(
      button: true,
      label: 'Active mode: ${mode.name}. Goal $goal hours, bedtime $bedtime, wake up $wake. Open mode settings',
      excludeSemantics: true,
      child: Pressable(
        onTap: onTap,
        child: LayoutBuilder(builder: (context, constraints) {
          final width = constraints.maxWidth;
          final compact = width < 340; // small phones (e.g. 320 dp wide)
          final padding = compact ? 16.0 : 20.0;
          final iconBox = (width * 0.16).clamp(52.0, 64.0);

          return AnimatedContainer(
            duration: const Duration(milliseconds: 600),
            curve: Curves.easeOutCubic,
            width: double.infinity,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(_radius),
              gradient: mode.gradient,
              border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
              boxShadow: [
                BoxShadow(
                  color: mode.colors.first.withValues(alpha: 0.38),
                  blurRadius: 26,
                  spreadRadius: -8,
                  offset: const Offset(0, 12),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(_radius - 1),
              child: Stack(
                children: [
                  // Decorative floating orbs behind the content.
                  Positioned(
                    right: -36,
                    top: -40,
                    child: Floating(amplitude: 10, period: const Duration(seconds: 5), child: _orb(150, 0.10)),
                  ),
                  Positioned(
                    left: width * 0.45,
                    bottom: -48,
                    child: Floating(amplitude: 6, period: const Duration(seconds: 7), child: _orb(96, 0.07)),
                  ),
                  Padding(
                    padding: EdgeInsets.all(padding),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            _statusBadge(),
                            const Spacer(),
                            Icon(Icons.chevron_right_rounded, size: 22, color: Colors.white.withValues(alpha: 0.8)),
                          ],
                        ),
                        SizedBox(height: compact ? 12 : 14),
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  AnimatedSwitcher(
                                    duration: const Duration(milliseconds: 400),
                                    child: Text(
                                      mode.name,
                                      key: ValueKey(mode.id),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppText.display(compact ? 23 : 26, color: Colors.white),
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    mode.tagline,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppText.body(13.5, color: Colors.white.withValues(alpha: 0.88), height: 1.35),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 12),
                            Floating(amplitude: 4, child: _iconBadge(iconBox)),
                          ],
                        ),
                        SizedBox(height: compact ? 14 : 16),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            _pill(Icons.flag_rounded, '${goal}h goal'),
                            _pill(Icons.bedtime_rounded, bedtime),
                            _pill(Icons.wb_sunny_rounded, wake),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        }),
      ),
    );
  }

  /// "● ACTIVE MODE" with a glowing dot, readable on every mode gradient.
  Widget _statusBadge() => Container(
        padding: const EdgeInsets.fromLTRB(9, 5, 11, 5),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.22),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.mint,
                boxShadow: [BoxShadow(color: AppColors.mint.withValues(alpha: 0.8), blurRadius: 6)],
              ),
            ),
            const SizedBox(width: 6),
            Text('ACTIVE MODE', style: AppText.label.copyWith(color: Colors.white)),
          ],
        ),
      );

  Widget _iconBadge(double size) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Colors.white.withValues(alpha: 0.16),
          border: Border.all(color: Colors.white.withValues(alpha: 0.24)),
        ),
        child: Icon(mode.icon, color: Colors.white, size: size * 0.52),
      );

  Widget _orb(double size, double alpha) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white.withValues(alpha: alpha)),
      );

  Widget _pill(IconData icon, String text) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.18),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: Colors.white),
            const SizedBox(width: 5),
            Text(text, style: AppText.body(12, color: Colors.white, weight: FontWeight.w800)),
          ],
        ),
      );
}
