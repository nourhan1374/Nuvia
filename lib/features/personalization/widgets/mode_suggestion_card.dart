import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/models/sleep_mode.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/glass_card.dart';
import '../state/mode_insight_providers.dart';
import '../state/personalization_providers.dart';

/// "Suggested for you" — shown when NUVIA thinks another mode may fit better.
/// It never switches modes on its own: the user opens the mode and decides.
class ModeSuggestionCard extends ConsumerWidget {
  const ModeSuggestionCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final suggestion = ref.watch(modeSuggestionProvider);
    final dismissed = ref.watch(dismissedSuggestionProvider);
    // An event-based suggestion (exam, trip, rota) takes this place when there is one.
    final hasEvent = ref.watch(eventSuggestionProvider) != null;
    final shown = !hasEvent && suggestion != null && suggestion.$1.id != dismissed ? suggestion : null;

    return AnimatedSize(
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeOutCubic,
      alignment: Alignment.topCenter,
      child: shown == null
          ? const SizedBox(width: double.infinity)
          : Padding(
              padding: const EdgeInsets.only(top: 14),
              child: _card(context, ref, shown.$1, shown.$2),
            ),
    );
  }

  Widget _card(BuildContext context, WidgetRef ref, SleepMode mode, String reason) {
    return GlassCard(
      onTap: () => context.push('/modes/${mode.id}'),
      padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
      gradient: LinearGradient(
        colors: [mode.colors.first.withValues(alpha: 0.28), mode.colors.last.withValues(alpha: 0.08)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      borderColor: mode.colors.first.withValues(alpha: 0.35),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(shape: BoxShape.circle, gradient: mode.gradient),
            child: Icon(mode.icon, color: Colors.white, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('SUGGESTED FOR YOU', style: AppText.label.copyWith(color: Colors.white70)),
                const SizedBox(height: 2),
                Text('Try ${mode.name} mode', style: AppText.display(15)),
                const SizedBox(height: 2),
                Text(reason, style: AppText.body(12, height: 1.35)),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Not now',
            onPressed: () => ref.read(dismissedSuggestionProvider.notifier).state = mode.id,
            icon: const Icon(Icons.close_rounded, color: AppColors.textLow, size: 20),
          ),
        ],
      ),
    );
  }
}
