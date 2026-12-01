import 'package:material_ui/material_ui.dart';

import '../../../core/models/sleep_mode.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/glass_card.dart';
import '../../../core/widgets/motion.dart';

/// Large gradient card for the mode that is currently on.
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

  @override
  Widget build(BuildContext context) {
    final goal = goalHours.toStringAsFixed(goalHours % 1 == 0 ? 0 : 1);
    return Semantics(
      button: true,
      label: 'Active mode: ${mode.name}. Goal $goal hours, bedtime $bedtime, wake up $wake. Open mode settings',
      child: Pressable(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 600),
          curve: Curves.easeOutCubic,
          height: 190,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(28),
            gradient: mode.gradient,
            boxShadow: [
              BoxShadow(
                color: mode.colors.first.withValues(alpha: 0.45),
                blurRadius: 30,
                spreadRadius: -6,
                offset: const Offset(0, 12),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(28),
            child: Stack(
              children: [
                // Decorative floating orbs
                Positioned(
                  right: -30,
                  top: -30,
                  child: Floating(
                    amplitude: 10,
                    period: const Duration(seconds: 5),
                    child: _orb(150, 0.10),
                  ),
                ),
                Positioned(
                  right: 50,
                  bottom: -40,
                  child: Floating(
                    amplitude: 6,
                    period: const Duration(seconds: 7),
                    child: _orb(90, 0.08),
                  ),
                ),
                Positioned(
                  right: 26,
                  top: 26,
                  child: Floating(amplitude: 5, child: Icon(mode.icon, color: Colors.white, size: 54)),
                ),
                Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text('ACTIVE MODE', style: AppText.label.copyWith(color: Colors.white)),
                      ),
                      const SizedBox(height: 10),
                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 400),
                        child: Text(
                          mode.name,
                          key: ValueKey(mode.id),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.display(28, color: Colors.white),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.only(right: 70),
                        child: Text(
                          mode.tagline,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.body(13.5, color: Colors.white.withValues(alpha: 0.85)),
                        ),
                      ),
                      const Spacer(),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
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
        ),
      ),
    );
  }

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
