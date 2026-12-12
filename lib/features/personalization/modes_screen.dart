import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/glass_card.dart';
import '../../core/widgets/motion.dart';
import 'hub/content/basics_content.dart';
import 'hub/widgets/hub_tips.dart';
import 'state/personalization_providers.dart';
import 'widgets/active_mode_card.dart';
import 'widgets/event_suggestion_card.dart';
import 'widgets/mode_suggestion_card.dart';
import 'widgets/programs/mode_program_panel.dart';
import 'widgets/routine_card.dart';
import 'widgets/schedule_editor.dart';
import 'widgets/schedule_insight_card.dart';
import 'widgets/sleep_balance_card.dart';
import 'widgets/sleep_calendar.dart';

/// Modes tab (Module 4): the user's sleep program.
///
/// Active mode → this week → schedule & routine.
class ModesScreen extends ConsumerWidget {
  const ModesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final active = ref.watch(activeModeProvider);
    final goal = ref.watch(sleepGoalProvider);
    final schedule = ref.watch(scheduleProvider);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        bottom: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 130),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              FadeSlideIn(child: Text('Sleep mode', style: AppText.display(26, weight: FontWeight.w700))),
              const SizedBox(height: 4),
              FadeSlideIn(
                delay: stagger(1),
                child: Text('Your mode, schedule and routine — shaped by your sensor history',
                    style: AppText.body(13.5)),
              ),
              const SizedBox(height: 18),
              FadeSlideIn(
                delay: stagger(2),
                child: ActiveModeCard(
                  mode: active,
                  goalHours: goal,
                  bedtime: tod(schedule.bedtime),
                  wake: tod(schedule.wake),
                  onTap: () => context.push('/modes/${active.id}'),
                ),
              ),
              Row(
                children: [
                  Expanded(
                    child: _QuickAction(
                      icon: Icons.auto_awesome_rounded,
                      label: active.id == 'doctor' ? 'Dashboard' : 'Open my space',
                      color: active.colors.first,
                      onTap: () => active.id == 'doctor' ? context.go('/doctor') : context.push('/hub/${active.id}'), // push: Back returns here
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _QuickAction(
                      icon: Icons.tune_rounded,
                      label: 'Mode settings',
                      color: AppColors.lavender,
                      onTap: () => context.push('/modes/${active.id}'),
                    ),
                  ),
                ],
              ),
              _QuickAction(
                icon: Icons.swap_horiz_rounded,
                label: 'Change mode',
                color: AppColors.sky,
                onTap: () => context.push('/modes/change'),
              ),
              const EventSuggestionCard(),
              const ModeSuggestionCard(),
              if (active.id != 'doctor') ...[
                const SizedBox(height: 14),
                FadeSlideIn(delay: stagger(3), child: ModeRecommendationsCard(mode: active)),
              ],
              const SectionHeader('This week'),
              FadeSlideIn(delay: stagger(3), child: const SleepCalendar()),
              const SizedBox(height: 14),
              FadeSlideIn(delay: stagger(4), child: const ScheduleInsightCard()),
              if (active.id != 'doctor') ...[
                const SizedBox(height: 14),
                const SleepBalanceCard(),
              ],
              SectionHeader(
                'Schedule',
                action: 'Edit goal',
                onAction: () => context.push('/modes/${active.id}'),
              ),
              ScheduleEditor(
                schedule: schedule,
                goalHours: goal,
                accent: active.colors.first,
                onChanged: (s) {
                  ref.read(personalizationControllerProvider).setSchedule(s);
                  showNuviaSnack(context, 'Schedule updated: ${tod(s.bedtime)} → ${tod(s.wake)}');
                },
              ),
              const SectionHeader("Tonight's routine"),
              const RoutineCard(),
              if (active.id != 'doctor') ...[
                const SizedBox(height: 12),
                CompactTipsSection(section: sleepBasicsSection, items: sleepBasicsSection.items, mode: active),
              ],
              const SizedBox(height: 18),
              Text(
                'Your mode changes what you see, your goals and who can view your data. '
                'Care modes only share data with people who accepted your invite.',
                style: AppText.body(12, color: AppColors.textLow, height: 1.5),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({required this.icon, required this.label, required this.color, required this.onTap});
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: GlassCard(
        onTap: onTap,
        radius: 18,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            Icon(icon, size: 18, color: color),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppText.body(13, color: AppColors.textHi, weight: FontWeight.w700),
              ),
            ),
            const Icon(Icons.chevron_right_rounded, size: 18, color: AppColors.textLow),
          ],
        ),
      ),
    );
  }
}
