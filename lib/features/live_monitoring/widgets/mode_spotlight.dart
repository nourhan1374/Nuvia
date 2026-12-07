import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/glass_card.dart';
import '../../../core/widgets/motion.dart';
import '../../personalization/state/mode_insight_providers.dart';

/// Home card whose content changes with the active personalization mode —
/// this is how Module 4 makes the dashboard dynamic.
class ModeSpotlight extends ConsumerWidget {
  const ModeSpotlight({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(activeModeProvider);
    // Worked out from the mode's own program and data (Module 4), so it
    // changes as soon as the user edits their exams, shifts, trip, etc.
    final spot = ref.watch(modeSpotlightProvider(mode.id));
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 500),
      transitionBuilder: (c, a) => FadeTransition(
        opacity: a,
        child: ScaleTransition(scale: Tween(begin: 0.95, end: 1.0).animate(a), child: c),
      ),
      child: Pressable(
        key: ValueKey(mode.id),
        onTap: () => mode.id == 'doctor' ? context.go('/doctor') : context.push('/hub/${mode.id}'), // push: Back returns here
        child: Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            gradient: LinearGradient(
              colors: [mode.colors.first.withValues(alpha: 0.35), mode.colors.last.withValues(alpha: 0.12)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            border: Border.all(color: mode.colors.first.withValues(alpha: 0.35)),
          ),
          child: Row(
            children: [
              Floating(
                amplitude: 4,
                period: const Duration(seconds: 3),
                child: Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: mode.gradient,
                    boxShadow: [BoxShadow(color: mode.colors.first.withValues(alpha: 0.5), blurRadius: 18)],
                  ),
                  child: Icon(mode.icon, color: Colors.white, size: 26),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${mode.name.toUpperCase()} MODE', style: AppText.label.copyWith(color: Colors.white70)),
                    const SizedBox(height: 3),
                    Text(spot.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.display(16)),
                    const SizedBox(height: 3),
                    Text(spot.body, maxLines: 3, overflow: TextOverflow.ellipsis, style: AppText.body(12.5, color: Colors.white70, height: 1.35)),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Column(
                children: [
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 84),
                    child: Text(spot.metricValue, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: AppText.display(20)),
                  ),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 84),
                    child: Text(spot.metricLabel, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: AppText.body(11, color: Colors.white70)),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
