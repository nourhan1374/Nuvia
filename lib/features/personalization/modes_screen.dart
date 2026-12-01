import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/providers.dart';
import '../../core/models/sleep_mode.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/glass_card.dart';
import '../../core/widgets/motion.dart';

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
              FadeSlideIn(child: Text('Sleep program', style: AppText.display(24, weight: FontWeight.w700))),
              const SizedBox(height: 4),
              FadeSlideIn(
                delay: stagger(1),
                child: Text('Based on your goal and sensor history', style: AppText.body(13.5)),
              ),
              const SizedBox(height: 18),
              FadeSlideIn(delay: stagger(2), child: const _SleepCalendar()),
              const SizedBox(height: 14),
              FadeSlideIn(delay: stagger(3), child: const _ProgramToggles()),
              const SectionHeader('Active mode'),
              FadeSlideIn(
                delay: stagger(4),
                child: _ActiveModeCard(
                  mode: active,
                  goal: goal,
                  bedtime: tod(schedule.bedtime),
                  wake: tod(schedule.wake),
                  onTap: () => context.push('/modes/${active.id}'),
                ),
              ),
              const SizedBox(height: 18),
              Text(
                'Your mode changes what you see, your goals and who can view your data. You can switch it from your Profile.',
                style: AppText.body(12, color: AppColors.textLow, height: 1.5),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ActiveModeCard extends StatelessWidget {
  const _ActiveModeCard({required this.mode, required this.goal, required this.bedtime, required this.wake, required this.onTap});
  final SleepMode mode;
  final double goal;
  final String bedtime, wake;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 600),
        curve: Curves.easeOutCubic,
        height: 190,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(28),
          gradient: mode.gradient,
          boxShadow: [BoxShadow(color: mode.colors.first.withValues(alpha: 0.45), blurRadius: 30, spreadRadius: -6, offset: const Offset(0, 12))],
        ),
        child: Stack(
          children: [
            // Decorative floating orbs
            Positioned(
              right: -30,
              top: -30,
              child: Floating(
                amplitude: 10,
                period: const Duration(seconds: 5),
                child: Container(
                  width: 150,
                  height: 150,
                  decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white.withValues(alpha: 0.10)),
                ),
              ),
            ),
            Positioned(
              right: 50,
              bottom: -40,
              child: Floating(
                amplitude: 6,
                period: const Duration(seconds: 7),
                child: Container(
                  width: 90,
                  height: 90,
                  decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white.withValues(alpha: 0.08)),
                ),
              ),
            ),
            Positioned(
              right: 26,
              top: 26,
              child: Floating(
                amplitude: 5,
                child: Icon(mode.icon, color: Colors.white, size: 54),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.2), borderRadius: BorderRadius.circular(20)),
                    child: Text('ACTIVE MODE', style: AppText.label.copyWith(color: Colors.white)),
                  ),
                  const SizedBox(height: 10),
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 400),
                    child: Text(mode.name, key: ValueKey(mode.id), style: AppText.display(28, color: Colors.white)),
                  ),
                  Text(mode.tagline, style: AppText.body(13.5, color: Colors.white.withValues(alpha: 0.85))),
                  const Spacer(),
                  Row(
                    children: [
                      _pill(Icons.flag_rounded, '${goal.toStringAsFixed(goal % 1 == 0 ? 0 : 1)}h goal'),
                      const SizedBox(width: 8),
                      _pill(Icons.bedtime_rounded, bedtime),
                      const SizedBox(width: 8),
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
  }

  Widget _pill(IconData i, String t) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.18), borderRadius: BorderRadius.circular(20)),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(i, size: 14, color: Colors.white),
            const SizedBox(width: 5),
            Text(t, style: AppText.body(12, color: Colors.white, weight: FontWeight.w800)),
          ],
        ),
      );
}

/// "Your sleep calendar" — this week, today highlighted, each past night's
/// score shown as a glowing dot.
class _SleepCalendar extends ConsumerStatefulWidget {
  const _SleepCalendar();

  @override
  ConsumerState<_SleepCalendar> createState() => _SleepCalendarState();
}

class _SleepCalendarState extends ConsumerState<_SleepCalendar> {
  int _selected = 6;

  @override
  Widget build(BuildContext context) {
    final nights = ref.watch(historyProvider);
    final today = DateTime.now();
    return GlassCard(
      padding: const EdgeInsets.fromLTRB(14, 16, 14, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text('Your sleep calendar', style: AppText.display(15.5)),
              const Spacer(),
              Text('${monthShort[today.month - 1]} ${today.year}', style: AppText.body(12)),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              for (var i = 0; i < 7; i++)
                Expanded(
                  child: Builder(builder: (context) {
                    final day = today.subtract(Duration(days: 6 - i));
                    final night = nights[6 - i];
                    final on = i == _selected;
                    return Pressable(
                      onTap: () => setState(() => _selected = i),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 350),
                        curve: Curves.easeOutBack,
                        margin: const EdgeInsets.symmetric(horizontal: 3),
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(16),
                          color: on ? Colors.white : Colors.white.withValues(alpha: 0.06),
                        ),
                        child: Column(
                          children: [
                            Text(weekdayShort[day.weekday - 1].substring(0, 2),
                                style: AppText.body(11, color: on ? AppColors.bg : AppColors.textLow, weight: FontWeight.w600)),
                            const SizedBox(height: 4),
                            Text('${day.day}', style: AppText.display(16, color: on ? AppColors.bg : Colors.white)),
                            const SizedBox(height: 4),
                            Container(
                              width: 6,
                              height: 6,
                              decoration: BoxDecoration(shape: BoxShape.circle, color: AppColors.score(night.score)),
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
                ),
            ],
          ),
          const SizedBox(height: 12),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 300),
            child: Builder(
              key: ValueKey(_selected),
              builder: (context) {
                final n = nights[6 - _selected];
                return Row(
                  children: [
                    Icon(Icons.nights_stay_rounded, size: 16, color: AppColors.score(n.score)),
                    const SizedBox(width: 6),
                    Text('Score ${n.score} · ${n.durationLabel} · ${hhmm(n.bedtime)} → ${hhmm(n.wakeTime)}',
                        style: AppText.body(12, color: Colors.white)),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _ProgramToggles extends ConsumerStatefulWidget {
  const _ProgramToggles();

  @override
  ConsumerState<_ProgramToggles> createState() => _ProgramTogglesState();
}

class _ProgramTogglesState extends ConsumerState<_ProgramToggles> {
  final Map<String, bool> _on = {'track': true, 'smart': true, 'dnd': false};

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(scheduleProvider);
    final bed = ref.watch(bedtimeReminderOnProvider);
    final alarm = ref.watch(alarmOnProvider);
    final items = [
      (Icons.bedtime_rounded, AppColors.lilac, 'Bed time', 'Reminder at ${tod(s.bedtime)}', bed,
          (bool v) {
            ref.read(bedtimeReminderOnProvider.notifier).state = v;
          }),
      (Icons.alarm_rounded, AppColors.amber, 'Alarm', 'Wake up at ${tod(s.wake)}', alarm,
          (bool v) {
            ref.read(alarmOnProvider.notifier).state = v;
          }),
      (Icons.sensors_rounded, AppColors.mint, 'Auto-track sleep', 'Starts when body pressure shows you lie down', _on['track']!,
          (bool v) {
            setState(() => _on['track'] = v);
          }),
      (Icons.wb_twilight_rounded, AppColors.sky, 'Smart wake window', 'Wakes you when your heart rate shows light sleep', _on['smart']!,
          (bool v) {
            setState(() => _on['smart'] = v);
          }),
      (Icons.do_not_disturb_on_rounded, AppColors.coral, 'Do not use phone', 'Silence notifications after bedtime', _on['dnd']!,
          (bool v) {
            setState(() => _on['dnd'] = v);
          }),
    ];
    return GlassCard(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        children: [
          for (final it in items)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              child: Row(
                children: [
                  AnimatedScale(
                    scale: it.$5 ? 1 : 0.85,
                    duration: const Duration(milliseconds: 300),
                    curve: Curves.easeOutBack,
                    child: IconBubble(it.$1, color: it.$2, size: 38),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(it.$3, style: AppText.body(14, color: Colors.white, weight: FontWeight.w600)),
                        Text(it.$4, style: AppText.body(11.5)),
                      ],
                    ),
                  ),
                  Switch(value: it.$5, onChanged: it.$6),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
