import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/providers.dart';
import '../../core/models/sleep_mode.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/motion.dart';
import '../../core/widgets/mode_tile.dart';
import '../../core/widgets/starfield_background.dart';
import 'state/personalization_providers.dart';

/// Switch to another sleep mode after sign-up (route `/modes/change`).
///
/// Opened from "Change mode" in a mode's space, the Modes tab and Profile.
/// It is a full-screen route outside the tab shell (see `app_router.dart`), so
/// every one of those buttons opens the same screen the same way.
/// The current mode is preselected; picking another and confirming saves it
/// to the account through [PersonalizationController.switchTo]. Only the mode
/// and its goal change: profile, devices, sleep history, schedule, routine,
/// care contacts and each mode's saved settings are kept.
class ChangeModeScreen extends ConsumerStatefulWidget {
  const ChangeModeScreen({super.key});

  @override
  ConsumerState<ChangeModeScreen> createState() => _ChangeModeScreenState();
}

class _ChangeModeScreenState extends ConsumerState<ChangeModeScreen> {
  late String _selectedId = ref.read(activeModeIdProvider);
  bool _saving = false;

  void _back() => context.canPop() ? context.pop() : context.go('/modes');

  Future<void> _confirm(SleepMode current, SleepMode next) async {
    if (_saving) return; // ignore repeated taps while saving
    if (next.id == current.id) {
      showNuviaSnack(context, '${current.name} is already your mode', icon: Icons.info_rounded);
      return;
    }

    final goal = ref.read(modePreferencesProvider.notifier).of(next).goalHours;
    final sure = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surfaceHi,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text('Switch to ${next.name}?', style: AppText.display(20)),
        content: Text(
          'Your sleep goal becomes ${_hours(goal)}h and the app shows ${next.name} content. '
          'Your sleep history, devices, schedule and the settings of ${current.name} are kept, '
          'so you can switch back at any time.',
          style: AppText.body(14, height: 1.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('Cancel', style: AppText.body(14, weight: FontWeight.w700)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('Switch', style: AppText.body(14, color: next.colors.first, weight: FontWeight.w800)),
          ),
        ],
      ),
    );
    if (sure != true || !mounted) return;

    setState(() => _saving = true);
    // Stand-in for the backend call that will store the mode.
    await Future<void>.delayed(const Duration(milliseconds: 600));
    if (!mounted) return;
    final ok = ref.read(personalizationControllerProvider).switchTo(next);
    setState(() => _saving = false);

    if (!ok) {
      showNuviaSnack(context, "Couldn't switch to ${next.name}. Please try again.", icon: Icons.error_rounded);
      return;
    }
    showNuviaSnack(context, "You're now in ${next.name} mode");
    // Same destinations as activating from a mode's details: Standard has no
    // themed space, every other mode opens its own.
    context.go(next.id == 'standard' ? '/modes' : '/hub/${next.id}');
  }

  static String _hours(double h) => h.toStringAsFixed(h % 1 == 0 ? 0 : 1);

  @override
  Widget build(BuildContext context) {
    final modes = ref.watch(userModesProvider); // Doctor is for doctor accounts only
    final current = ref.watch(activeModeProvider);
    final selected = modes.firstWhere((m) => m.id == _selectedId, orElse: () => current);
    final isSame = selected.id == current.id;
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return StarfieldBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          bottom: false,
          child: Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      CircleIconButton(icon: Icons.arrow_back_rounded, onTap: _back),
                      const SizedBox(height: 16),
                      FadeSlideIn(child: Text('Change mode', style: AppText.display(22, weight: FontWeight.w700))),
                      const SizedBox(height: 6),
                      FadeSlideIn(
                        delay: stagger(1),
                        child: Text(
                          "You're in ${current.name} mode. Pick another one — your sleep history and devices stay as they are.",
                          style: AppText.body(14, height: 1.45),
                        ),
                      ),
                      const SizedBox(height: 20),
                      for (var i = 0; i < modes.length; i++) ...[
                        FadeSlideIn(
                          delay: stagger(2 + i, base: 80, step: 35),
                          child: ModeTile(
                            mode: modes[i],
                            selected: modes[i].id == selected.id,
                            badge: modes[i].id == current.id ? 'Current' : null,
                            onTap: _saving ? () {} : () => setState(() => _selectedId = modes[i].id),
                          ),
                        ),
                        const SizedBox(height: 10),
                      ],
                    ],
                  ),
                ),
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(20, 8, 20, bottomInset + 8),
                child: GradientButton(
                  label: isSame ? 'Pick a different mode' : 'Switch to ${selected.name}',
                  icon: isSame ? null : Icons.swap_horiz_rounded,
                  gradient: selected.gradient,
                  loading: _saving,
                  onPressed: isSame ? null : () => _confirm(current, selected),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
