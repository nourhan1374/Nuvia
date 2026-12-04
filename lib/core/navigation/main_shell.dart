import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../widgets/starfield_background.dart';

/// Hosts the five main destinations behind one shared animated sky and a
/// floating bottom bar.
class MainShell extends StatelessWidget {
  const MainShell({super.key, required this.shell});
  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context) {
    return StarfieldBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        extendBody: true,
        body: shell,
        bottomNavigationBar: NuviaNavBar(
          index: shell.currentIndex,
          onTap: (i) {
            HapticFeedback.lightImpact();
            shell.goBranch(i, initialLocation: i == shell.currentIndex);
          },
        ),
      ),
    );
  }
}

class NuviaNavBar extends StatelessWidget {
  const NuviaNavBar({super.key, required this.index, required this.onTap});
  final int index;
  final ValueChanged<int> onTap;

  static const _items = [
    (Icons.bedtime_rounded, 'Home'),
    (Icons.sensors_rounded, 'Live'),
    (Icons.insights_rounded, 'History'),
    (Icons.tune_rounded, 'Sleep mode'),
    (Icons.auto_awesome_rounded, 'AI insights'),
  ];

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
        child: Container(
          height: 70,
          decoration: BoxDecoration(
            color: const Color(0xF2182079),
            borderRadius: BorderRadius.circular(26),
            border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
            boxShadow: [
              BoxShadow(color: Colors.black.withValues(alpha: 0.45), blurRadius: 30, offset: const Offset(0, 10)),
              BoxShadow(color: AppColors.violet.withValues(alpha: 0.12), blurRadius: 40, spreadRadius: -10),
            ],
          ),
          child: LayoutBuilder(builder: (context, c) {
            final w = c.maxWidth / _items.length;
            return Stack(
              children: [
                // Sliding glow blob behind the active item.
                AnimatedPositioned(
                  duration: const Duration(milliseconds: 480),
                  curve: Curves.easeOutBack,
                  left: index * w + (w - 56) / 2,
                  top: 7,
                  child: Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(colors: [
                        AppColors.violet.withValues(alpha: 0.45),
                        AppColors.violet.withValues(alpha: 0),
                      ]),
                    ),
                  ),
                ),
                // Small moon indicator riding on top.
                AnimatedPositioned(
                  duration: const Duration(milliseconds: 480),
                  curve: Curves.easeOutBack,
                  left: index * w + w / 2 - 12,
                  top: 0,
                  child: Container(
                    width: 24,
                    height: 3,
                    decoration: BoxDecoration(
                      gradient: AppColors.aurora,
                      borderRadius: BorderRadius.circular(3),
                      boxShadow: [BoxShadow(color: AppColors.teal.withValues(alpha: 0.8), blurRadius: 8)],
                    ),
                  ),
                ),
                Row(
                  children: [
                    for (var i = 0; i < _items.length; i++)
                      Expanded(
                        child: _NavItem(
                          icon: _items[i].$1,
                          label: _items[i].$2,
                          active: i == index,
                          onTap: () => onTap(i),
                        ),
                      ),
                  ],
                ),
              ],
            );
          }),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({required this.icon, required this.label, required this.active, required this.onTap});
  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final iconWidget = Icon(icon, size: 24, color: active ? Colors.white : AppColors.textLow);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          AnimatedScale(
            scale: active ? 1.15 : 1,
            duration: const Duration(milliseconds: 350),
            curve: Curves.easeOutBack,
            child: active
                ? ShaderMask(
                    shaderCallback: (r) => const LinearGradient(
                      colors: [Colors.white, AppColors.teal],
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                    ).createShader(r),
                    blendMode: BlendMode.srcIn,
                    child: iconWidget,
                  )
                : iconWidget,
          ),
          const SizedBox(height: 4),
          AnimatedDefaultTextStyle(
            duration: const Duration(milliseconds: 250),
            style: AppText.body(
              11,
              weight: active ? FontWeight.w800 : FontWeight.w600,
              color: active ? AppColors.textHi : AppColors.textLow,
            ),
            // Longer labels ("Sleep mode", "AI insights") shrink a little on narrow phones.
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: FittedBox(fit: BoxFit.scaleDown, child: Text(label, maxLines: 1)),
            ),
          ),
        ],
      ),
    );
  }
}
