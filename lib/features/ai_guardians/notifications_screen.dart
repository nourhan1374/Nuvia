import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/glass_card.dart';
import '../../core/widgets/motion.dart';
import '../../core/widgets/starfield_background.dart';
import 'insights_screen.dart';

/// Notification centre: guardian alerts + system messages. Swipe to dismiss.
class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});

  @override
  ConsumerState<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _SystemNote {
  const _SystemNote(this.id, this.icon, this.color, this.title, this.body, this.when);
  final String id;
  final IconData icon;
  final Color color;
  final String title, body, when;
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> {
  final List<_SystemNote> _system = [
    const _SystemNote('s1', Icons.wb_twilight_rounded, AppColors.amber, 'Your morning report is ready', 'Score 84 · 7h 24m of sleep', 'Today · 07:02'),
    const _SystemNote('s2', Icons.calendar_month_rounded, AppColors.sky, 'Weekly summary', 'Average score up 4 points from last week', 'Sun · 09:00'),
    const _SystemNote('s3', Icons.system_update_rounded, AppColors.lavender, 'Mattress firmware v1.4.2', 'Improved breathing-signal filtering', 'Sat · 14:20'),
    const _SystemNote('s4', Icons.alarm_rounded, AppColors.teal, 'Time to wind down', 'Bedtime in 30 minutes', 'Fri · 22:30'),
  ];
  final Set<String> _dismissedAlerts = {};

  @override
  Widget build(BuildContext context) {
    final alerts = ref.watch(alertsProvider).where((a) => !_dismissedAlerts.contains(a.id)).toList();
    final empty = alerts.isEmpty && _system.isEmpty;
    return Scaffold(
      body: StarfieldBackground(
        intensity: 0.7,
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
                child: Row(
                  children: [
                    CircleIconButton(icon: Icons.arrow_back_rounded, onTap: () => context.pop()),
                    const SizedBox(width: 14),
                    Expanded(child: Text('Notifications', style: AppText.display(22, weight: FontWeight.w700))),
                    TextButton(
                      onPressed: () {
                        for (final a in alerts) {
                          ref.read(alertsProvider.notifier).markReviewed(a.id);
                        }
                      },
                      child: Text('Mark all read', style: AppText.body(13, color: AppColors.lavender, weight: FontWeight.w700)),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: empty
                    ? Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Floating(child: IconBubble(Icons.notifications_off_rounded, color: AppColors.lavender, size: 76)),
                            const SizedBox(height: 16),
                            Text('All quiet tonight', style: AppText.display(20)),
                            const SizedBox(height: 6),
                            Text('You\'re all caught up.', style: AppText.body(14)),
                          ],
                        ),
                      )
                    : ListView(
                        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                        children: [
                          if (alerts.isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 10, left: 4), child: Text('GUARDIAN ALERTS', style: AppText.label)),
                          for (var i = 0; i < alerts.length; i++)
                            FadeSlideIn(
                              key: ValueKey(alerts[i].id),
                              delay: stagger(i),
                              child: _Swipe(
                                id: alerts[i].id,
                                onDismissed: () => setState(() => _dismissedAlerts.add(alerts[i].id)),
                                child: AlertTile(alert: alerts[i]),
                              ),
                            ),
                          if (_system.isNotEmpty)
                            Padding(padding: const EdgeInsets.fromLTRB(4, 14, 0, 10), child: Text('UPDATES', style: AppText.label)),
                          for (var i = 0; i < _system.length; i++)
                            FadeSlideIn(
                              key: ValueKey(_system[i].id),
                              delay: stagger(alerts.length + i),
                              child: _Swipe(
                                id: _system[i].id,
                                onDismissed: () => setState(() => _system.removeAt(i)),
                                child: Padding(
                                  padding: const EdgeInsets.only(bottom: 10),
                                  child: GlassCard(
                                    padding: const EdgeInsets.all(14),
                                    radius: 20,
                                    child: Row(
                                      children: [
                                        IconBubble(_system[i].icon, color: _system[i].color, size: 44),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text(_system[i].title, style: AppText.body(14, color: AppColors.textHi, weight: FontWeight.w700)),
                                              const SizedBox(height: 2),
                                              Text(_system[i].body, style: AppText.body(12.5)),
                                              const SizedBox(height: 2),
                                              Text(_system[i].when, style: AppText.body(11.5, color: AppColors.textLow)),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          const SizedBox(height: 8),
                          Center(child: Text('Swipe left to dismiss', style: AppText.body(11.5, color: AppColors.textLow))),
                        ],
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Swipe extends StatelessWidget {
  const _Swipe({required this.id, required this.onDismissed, required this.child});
  final String id;
  final VoidCallback onDismissed;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Dismissible(
      key: ValueKey('dismiss-$id'),
      direction: DismissDirection.endToStart,
      onDismissed: (_) => onDismissed(),
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 24),
        margin: const EdgeInsets.only(bottom: 10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          gradient: LinearGradient(colors: [Colors.transparent, AppColors.coral.withValues(alpha: 0.35)]),
        ),
        child: const Icon(Icons.delete_sweep_rounded, color: AppColors.coral),
      ),
      child: child,
    );
  }
}
