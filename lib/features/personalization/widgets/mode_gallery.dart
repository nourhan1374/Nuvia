import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/providers.dart';
import '../../../core/models/sleep_mode.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/glass_card.dart';
import '../../../core/widgets/motion.dart';
import '../state/personalization_providers.dart';

/// Every mode as a two-column grid, split into lifestyle modes and modes that
/// involve other people (care & family). Tapping opens the mode's details,
/// where the user previews and activates it.
class ModeGallery extends ConsumerWidget {
  const ModeGallery({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final modes = ref.watch(modesProvider);
    final activeId = ref.watch(activeModeIdProvider);
    final lifestyle = [for (final m in modes) if (!m.hasDependents) m];
    final care = [for (final m in modes) if (m.hasDependents) m];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _group(context, 'LIFESTYLE', lifestyle, activeId, 0),
        const SizedBox(height: 18),
        _group(context, 'CARE & FAMILY', care, activeId, lifestyle.length),
      ],
    );
  }

  Widget _group(BuildContext context, String title, List<SleepMode> modes, String activeId, int delayOffset) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 10),
          child: Text(title, style: AppText.label),
        ),
        LayoutBuilder(builder: (context, c) {
          const gap = 12.0;
          final w = (c.maxWidth - gap) / 2;
          return Wrap(
            spacing: gap,
            runSpacing: gap,
            children: [
              for (var i = 0; i < modes.length; i++)
                FadeSlideIn(
                  delay: stagger(delayOffset + i, base: 120, step: 45),
                  child: SizedBox(
                    width: w,
                    child: ModeTile(
                      mode: modes[i],
                      active: modes[i].id == activeId,
                      onTap: () => context.push('/modes/${modes[i].id}'),
                    ),
                  ),
                ),
            ],
          );
        }),
      ],
    );
  }
}

/// One mode in the gallery.
class ModeTile extends StatelessWidget {
  const ModeTile({super.key, required this.mode, required this.active, required this.onTap});
  final SleepMode mode;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: active,
      label: '${mode.name} mode. ${mode.tagline}${active ? '. Active' : ''}',
      child: Pressable(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 400),
          curve: Curves.easeOutCubic,
          height: 158,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            gradient: LinearGradient(
              colors: [
                mode.colors.first.withValues(alpha: active ? 0.42 : 0.20),
                mode.colors.last.withValues(alpha: active ? 0.18 : 0.06),
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            border: Border.all(
              color: active ? Colors.white.withValues(alpha: 0.55) : mode.colors.first.withValues(alpha: 0.28),
              width: active ? 1.4 : 1,
            ),
            boxShadow: active
                ? [BoxShadow(color: mode.colors.first.withValues(alpha: 0.35), blurRadius: 22, spreadRadius: -6)]
                : const [],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Hero(
                    tag: 'mode-icon-${mode.id}',
                    child: Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: mode.gradient,
                        boxShadow: [BoxShadow(color: mode.colors.first.withValues(alpha: 0.45), blurRadius: 14)],
                      ),
                      child: Icon(mode.icon, color: Colors.white, size: 23),
                    ),
                  ),
                  const Spacer(),
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 300),
                    transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
                    child: active
                        ? Container(
                            key: const ValueKey('on'),
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text('ON', style: AppText.body(10, color: AppColors.bg, weight: FontWeight.w800)),
                          )
                        : const SizedBox(key: ValueKey('off')),
                  ),
                ],
              ),
              const Spacer(),
              Text(
                mode.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppText.display(15),
              ),
              const SizedBox(height: 2),
              Text(
                mode.tagline,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppText.body(11.5, height: 1.3),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// "Suggested for you" — shown when NUVIA thinks another mode may fit better.
/// It never switches modes on its own: the user opens the mode and decides.
class ModeSuggestionCard extends ConsumerWidget {
  const ModeSuggestionCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final suggestion = ref.watch(modeSuggestionProvider);
    final dismissed = ref.watch(dismissedSuggestionProvider);
    final shown = suggestion != null && suggestion.$1.id != dismissed ? suggestion : null;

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
