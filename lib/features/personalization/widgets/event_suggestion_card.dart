import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/api/providers.dart';
import '../../../core/models/sleep_mode.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/glass_card.dart';
import '../logic/mode_insights.dart';
import '../state/mode_insight_providers.dart';
import '../state/personalization_providers.dart';

/// Suggests switching modes because of an exam, trip or rota the user entered.
/// It never switches on its own: "Switch" asks for confirmation, "Not now"
/// hides this suggestion for good (saved with the account).
///
/// [onlyFor] limits it to one mode, e.g. inside that mode's space.
class EventSuggestionCard extends ConsumerStatefulWidget {
  const EventSuggestionCard({super.key, this.onlyFor});
  final String? onlyFor;

  @override
  ConsumerState<EventSuggestionCard> createState() => _EventSuggestionCardState();
}

class _EventSuggestionCardState extends ConsumerState<EventSuggestionCard> {
  bool _switching = false;

  Future<void> _switch(SleepMode mode) async {
    final sure = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surfaceHi,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text('Switch to ${mode.name}?', style: AppText.display(20)),
        content: Text(
          'Your history, devices, schedule and every mode\'s settings are kept. You can switch back at any time.',
          style: AppText.body(14, height: 1.5),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text('Cancel', style: AppText.body(14, weight: FontWeight.w700))),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('Switch', style: AppText.body(14, color: mode.colors.first, weight: FontWeight.w800)),
          ),
        ],
      ),
    );
    if (sure != true || !mounted) return;
    setState(() => _switching = true);
    final ok = ref.read(personalizationControllerProvider).switchTo(mode);
    setState(() => _switching = false);
    if (!ok) {
      showNuviaSnack(context, "Couldn't switch to ${mode.name}", icon: Icons.error_rounded);
      return;
    }
    showNuviaSnack(context, "You're now in ${mode.name} mode");
    context.go('/hub/${mode.id}');
  }

  @override
  Widget build(BuildContext context) {
    final EventSuggestion? found = ref.watch(eventSuggestionProvider);
    final s = found != null && (widget.onlyFor == null || widget.onlyFor == found.modeId) ? found : null;
    final mode = s == null ? null : modeById(ref.watch(modesProvider), s.modeId);

    return AnimatedSize(
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeOutCubic,
      alignment: Alignment.topCenter,
      child: s == null || mode == null
          ? const SizedBox(width: double.infinity)
          : Padding(
              padding: const EdgeInsets.only(top: 14),
              child: GlassCard(
                padding: const EdgeInsets.fromLTRB(16, 14, 12, 10),
                gradient: LinearGradient(
                  colors: [mode.colors.first.withValues(alpha: 0.32), mode.colors.last.withValues(alpha: 0.1)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderColor: mode.colors.first.withValues(alpha: 0.45),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(shape: BoxShape.circle, gradient: mode.gradient),
                          child: Icon(mode.icon, color: Colors.white, size: 20),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('BASED ON WHAT YOU ADDED', style: AppText.label.copyWith(color: Colors.white70)),
                              Text('Switch to ${mode.name} mode?', style: AppText.display(15)),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(s.reason, style: AppText.body(12.5, height: 1.4)),
                    const SizedBox(height: 4),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        TextButton(
                          onPressed: _switching
                              ? null
                              : () {
                                  ref.read(modeProgramsProvider.notifier).dismissSuggestion(s.key);
                                  showNuviaSnack(context, "Okay — we won't suggest this again",
                                      icon: Icons.check_rounded);
                                },
                          child: Text('Not now',
                              style: AppText.body(13, color: AppColors.textMid, weight: FontWeight.w700)),
                        ),
                        const SizedBox(width: 4),
                        TextButton(
                          onPressed: _switching ? null : () => _switch(mode),
                          child: Text('Switch', style: AppText.body(13, color: Colors.white, weight: FontWeight.w800)),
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
