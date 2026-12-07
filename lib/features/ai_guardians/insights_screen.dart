import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/mock_repository.dart';
import '../../core/api/providers.dart';
import '../../core/models/guardian.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/glass_card.dart';
import '../../core/widgets/motion.dart';
import '../../core/widgets/sensor_chart.dart';
import '../../core/widgets/night_charts.dart';
import '../personalization/widgets/programs/mode_program_panel.dart';
import 'widgets/ai_orb.dart';
import 'widgets/journal_sheet.dart';

/// AI insights: last night's summary on top, then three small tabs instead
/// of one long page — Guardians (baseline + guardians), Plan (recommendations
/// + 7-day plan) and Journal (lifestyle journal + alert history).
class InsightsScreen extends ConsumerStatefulWidget {
  const InsightsScreen({super.key});

  @override
  ConsumerState<InsightsScreen> createState() => _InsightsScreenState();
}

class _InsightsScreenState extends ConsumerState<InsightsScreen> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final unread = ref.watch(unreadAlertsProvider);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        bottom: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 130),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              FadeSlideIn(
                child: Row(
                  children: [
                    Expanded(child: Text('AI insights', style: AppText.display(26, weight: FontWeight.w700))),
                    CircleIconButton(
                      icon: Icons.notifications_rounded,
                      badge: unread,
                      onTap: () => context.push('/notifications'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              FadeSlideIn(
                delay: stagger(1),
                child: GlassCard(
                  glow: AppColors.violet,
                  gradient: LinearGradient(
                    colors: [AppColors.violet.withValues(alpha: 0.22), AppColors.teal.withValues(alpha: 0.06)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const AiOrb(size: 84),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const ChipTag('Last night', color: AppColors.teal, icon: Icons.auto_awesome_rounded),
                            const SizedBox(height: 10),
                            TypewriterText(
                              MockRepository.tonightSummary(ref.watch(historyProvider).first),
                              style: AppText.body(14, color: AppColors.textHi, height: 1.5),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 18),
              FadeSlideIn(
                delay: stagger(2),
                child: SegmentedPill(
                  options: const ['Guardians', 'Plan', 'Journal'],
                  index: _tab,
                  onChanged: (i) => setState(() => _tab = i),
                ),
              ),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 300),
                switchInCurve: Curves.easeOutCubic,
                transitionBuilder: (child, a) => FadeTransition(opacity: a, child: child),
                child: KeyedSubtree(
                  key: ValueKey(_tab),
                  child: switch (_tab) {
                    0 => const _GuardiansTab(),
                    1 => const _PlanTab(),
                    _ => const _JournalTab(),
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Your personal baseline and the two Guardians.
class _GuardiansTab extends StatelessWidget {
  const _GuardiansTab();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHeader('Your personal baseline'),
        const _BaselineCard(),
        const SectionHeader('Guardians'),
        const _GuardianCard(
          keyName: 'asthma',
          icon: Icons.air_rounded,
          title: 'Asthma Sleep Guardian',
          description: 'Watches breathing rate, cough sounds, humidity and air quality for patterns unusual for you.',
          color: AppColors.teal,
          sensors: ['ADXL355', 'INMP441', 'SHT31', 'SGP30'],
        ),
        const SizedBox(height: 12),
        const _GuardianCard(
          keyName: 'nightmare',
          icon: Icons.psychology_rounded,
          title: 'Nightmare Guardian',
          description: 'Looks for sudden strong movement and load shifts with heart-rate spikes during estimated REM sleep.',
          color: AppColors.lilac,
          sensors: ['ADXL355', 'FSR', 'INMP441'],
        ),
        const SizedBox(height: 10),
        Text(
          'Guardians flag unusual patterns compared with your own baseline. They do not diagnose asthma attacks or nightmares.',
          style: AppText.body(11.5, color: AppColors.textLow, height: 1.45),
        ),
      ],
    );
  }
}

/// Recommendations and the 7-day plan.
class _PlanTab extends ConsumerWidget {
  const _PlanTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(activeModeProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // SR18: the active personalization mode changes the recommendations.
        if (mode.id != 'doctor') ...[
          const SectionHeader('For your mode'),
          ModeRecommendationsCard(mode: mode),
        ],
        const SectionHeader('Recommendations'),
        const _RecommendationCarousel(),
        const SectionHeader('Your 7-day plan'),
        const _PlanCard(),
      ],
    );
  }
}

/// Lifestyle journal and recent alerts.
class _JournalTab extends ConsumerWidget {
  const _JournalTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final alerts = ref.watch(alertsProvider);
    final journal = ref.watch(journalProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader('Lifestyle journal', action: '+ Add entry', onAction: () => showJournalSheet(context)),
        for (final e in journal.take(3)) _JournalTile(entry: e),
        SectionHeader('Alert history', action: 'See all', onAction: () => context.push('/notifications')),
        for (final a in alerts) AlertTile(alert: a),
      ],
    );
  }
}

class _BaselineCard extends ConsumerStatefulWidget {
  const _BaselineCard();

  @override
  ConsumerState<_BaselineCard> createState() => _BaselineCardState();
}

class _BaselineCardState extends ConsumerState<_BaselineCard> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final night = ref.watch(historyProvider).first;
    final isHr = _tab == 0;
    final values = isHr ? night.heartRate : night.respiration;
    final band = isHr ? (55.0, 68.0) : (13.5, 17.0);
    final within = values.where((v) => v >= band.$1 && v <= band.$2).length / values.length;
    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SegmentedPill(options: const ['Heart rate', 'Breathing rate'], index: _tab, height: 38, onChanged: (i) => setState(() => _tab = i)),
          const SizedBox(height: 16),
          Row(
            children: [
              Container(width: 18, height: 8, decoration: BoxDecoration(color: AppColors.teal.withValues(alpha: 0.25), borderRadius: BorderRadius.circular(3))),
              const SizedBox(width: 6),
              Text('Your usual range', style: AppText.body(11.5)),
              const SizedBox(width: 14),
              Container(width: 18, height: 3, color: isHr ? AppColors.coral : AppColors.sky),
              const SizedBox(width: 6),
              Text('Last night', style: AppText.body(11.5)),
            ],
          ),
          const SizedBox(height: 12),
          GrowingLineChart(
            key: ValueKey(_tab),
            values: values,
            colors: isHr ? const [AppColors.coral, AppColors.amber] : const [AppColors.sky, AppColors.teal],
            unit: isHr ? 'bpm' : '/min',
            minY: isHr ? 40 : 8,
            maxY: isHr ? 90 : 24,
            interval: isHr ? 10 : 4,
            band: band,
            xLabel: (i) => hhmm(night.bedtime.add(Duration(minutes: i * 10))),
          ),
          const SizedBox(height: 10),
          Text(
            'Built from 21 nights of heart rate data. Last night stayed within your usual range ${(within * 100).round()}% of the time.',
            style: AppText.body(12.5, height: 1.45),
          ),
        ],
      ),
    );
  }
}

class _GuardianCard extends ConsumerWidget {
  const _GuardianCard({
    required this.keyName,
    required this.icon,
    required this.title,
    required this.description,
    required this.color,
    required this.sensors,
  });

  final List<String> sensors;
  final String keyName;
  final IconData icon;
  final String title;
  final String description;
  final Color color;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final on = ref.watch(guardiansProvider)[keyName] ?? false;
    return AnimatedOpacity(
      duration: const Duration(milliseconds: 300),
      opacity: on ? 1 : 0.6,
      child: GlassCard(
        glow: on ? color : null,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 58,
              height: 58,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  if (on) RippleRings(size: 58, color: color, count: 2),
                  IconBubble(icon, color: color, size: 42),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: AppText.body(15, color: AppColors.textHi, weight: FontWeight.w800)),
                  const SizedBox(height: 4),
                  Text(description, style: AppText.body(12.5, height: 1.4)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 4,
                    runSpacing: 4,
                    children: [
                      for (final name in sensors)
                        Builder(builder: (context) {
                          final info = kSensors.firstWhere((k) => k.part == name);
                          return Container(
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                            decoration: BoxDecoration(color: info.color.withValues(alpha: 0.18), borderRadius: BorderRadius.circular(8)),
                            child: Row(mainAxisSize: MainAxisSize.min, children: [
                              Icon(info.icon, size: 11, color: info.color),
                              const SizedBox(width: 3),
                              Text(info.name, style: AppText.body(11, color: info.color, weight: FontWeight.w600)),
                            ]),
                          );
                        }),
                    ],
                  ),
                  const SizedBox(height: 8),
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 300),
                    child: Row(
                      key: ValueKey(on),
                      children: [
                        if (on) PulsingDot(color: color, size: 6),
                        if (!on) const Icon(Icons.pause_circle_rounded, size: 14, color: AppColors.textLow),
                        if (!on) const SizedBox(width: 4),
                        Text(
                          on ? 'Watching · nothing unusual right now' : 'Paused',
                          style: AppText.body(12, color: on ? color : AppColors.textLow, weight: FontWeight.w700),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Switch(value: on, onChanged: (_) => ref.read(guardiansProvider.notifier).toggle(keyName)),
          ],
        ),
      ),
    );
  }
}

class _RecommendationCarousel extends ConsumerStatefulWidget {
  const _RecommendationCarousel();

  @override
  ConsumerState<_RecommendationCarousel> createState() => _RecommendationCarouselState();
}

class _RecommendationCarouselState extends ConsumerState<_RecommendationCarousel> {
  final _pc = PageController(viewportFraction: 0.86);
  int _page = 0;

  @override
  void dispose() {
    _pc.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final items = ref.watch(insightsProvider);
    return Column(
      children: [
        SizedBox(
          height: 178,
          child: OverflowBox(
            maxWidth: MediaQuery.sizeOf(context).width,
            child: PageView.builder(
              controller: _pc,
              itemCount: items.length,
              onPageChanged: (i) => setState(() => _page = i),
              itemBuilder: (context, i) => AnimatedBuilder(
                animation: _pc,
                builder: (context, child) {
                  final page = _pc.hasClients && _pc.position.haveDimensions ? (_pc.page ?? 0) : 0.0;
                  final d = (page - i).abs().clamp(0.0, 1.0).toDouble();
                  return Transform.scale(scale: 1.0 - 0.08 * d, child: Opacity(opacity: 1.0 - 0.4 * d, child: child));
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: _InsightCard(insight: items[i]),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var i = 0; i < items.length; i++)
              AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                margin: const EdgeInsets.symmetric(horizontal: 3),
                width: i == _page ? 22 : 6,
                height: 6,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(6),
                  color: i == _page ? items[i].color : Colors.white.withValues(alpha: 0.18),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _InsightCard extends StatelessWidget {
  const _InsightCard({required this.insight});
  final Insight insight;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: LinearGradient(
          colors: [insight.color.withValues(alpha: 0.22), insight.color.withValues(alpha: 0.05)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        border: Border.all(color: insight.color.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              IconBubble(insight.icon, color: insight.color, size: 40),
              const Spacer(),
              ChipTag(insight.tag, color: insight.color),
            ],
          ),
          const Spacer(),
          Text(insight.title, style: AppText.display(16)),
          const SizedBox(height: 6),
          Text(insight.body, maxLines: 3, overflow: TextOverflow.ellipsis, style: AppText.body(13, height: 1.4)),
        ],
      ),
    );
  }
}

class _PlanCard extends ConsumerWidget {
  const _PlanCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plan = ref.watch(planProvider);
    final done = plan.where((p) => p.done).length;
    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Better-sleep plan', style: AppText.display(16)),
                    Text('$done of ${plan.length} habits this week', style: AppText.body(12.5)),
                  ],
                ),
              ),
              AnimatedNumber(
                value: done / plan.length * 100,
                suffix: '%',
                duration: const Duration(milliseconds: 500),
                style: AppText.display(22, color: AppColors.teal),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: done / plan.length),
              duration: const Duration(milliseconds: 500),
              curve: Curves.easeOutCubic,
              builder: (context, v, _) => LinearProgressIndicator(
                value: v,
                minHeight: 8,
                backgroundColor: Colors.white.withValues(alpha: 0.07),
                valueColor: const AlwaysStoppedAnimation(AppColors.teal),
              ),
            ),
          ),
          const SizedBox(height: 10),
          for (var i = 0; i < plan.length; i++)
            Pressable(
              scale: 0.98,
              onTap: () => ref.read(planProvider.notifier).toggle(i),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 7),
                child: Row(
                  children: [
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 300),
                      width: 26,
                      height: 26,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: plan[i].done ? AppColors.aurora : null,
                        border: Border.all(color: plan[i].done ? Colors.transparent : AppColors.textLow),
                      ),
                      child: AnimatedScale(
                        scale: plan[i].done ? 1 : 0,
                        duration: const Duration(milliseconds: 300),
                        curve: Curves.easeOutBack,
                        child: const Icon(Icons.check_rounded, size: 16, color: Colors.white),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          AnimatedDefaultTextStyle(
                            duration: const Duration(milliseconds: 300),
                            style: AppText.body(
                              14,
                              color: plan[i].done ? AppColors.textLow : AppColors.textHi,
                              weight: FontWeight.w700,
                            ).copyWith(decoration: plan[i].done ? TextDecoration.lineThrough : null),
                            child: Text(plan[i].title),
                          ),
                          Text(plan[i].subtitle, style: AppText.body(12, color: AppColors.textLow)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _JournalTile extends StatelessWidget {
  const _JournalTile({required this.entry});
  final JournalEntry entry;

  @override
  Widget build(BuildContext context) {
    final d = entry.date;
    Widget item(IconData i, String t, Color c) => Padding(
          padding: const EdgeInsets.only(right: 12),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(i, size: 15, color: c),
            const SizedBox(width: 4),
            Text(t, style: AppText.body(12.5, color: AppColors.textHi, weight: FontWeight.w700)),
          ]),
        );
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: GlassCard(
        padding: const EdgeInsets.all(14),
        radius: 20,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${weekdayShort[d.weekday - 1]} ${d.day} ${monthShort[d.month - 1]}', style: AppText.body(12, color: AppColors.textLow, weight: FontWeight.w700)),
            const SizedBox(height: 8),
            Wrap(
              runSpacing: 6,
              children: [
                item(Icons.local_cafe_rounded, '${entry.caffeineCups} cups', AppColors.amber),
                item(Icons.directions_run_rounded, '${entry.exerciseMin} min', AppColors.mint),
                item(Icons.psychology_rounded, 'Stress ${entry.stress}/5', AppColors.coral),
                item(Icons.phone_iphone_rounded, '${entry.screenMin} min', AppColors.sky),
              ],
            ),
            if (entry.note.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text('“${entry.note}”', style: AppText.body(12.5, height: 1.4)),
            ],
          ],
        ),
      ),
    );
  }
}

Color severityColor(AlertSeverity s) => switch (s) {
      AlertSeverity.info => AppColors.sky,
      AlertSeverity.notice => AppColors.amber,
      AlertSeverity.attention => AppColors.coral,
    };

String relativeTime(DateTime t) {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(t.year, t.month, t.day);
  final diff = today.difference(day).inDays;
  final label = diff <= 0 ? 'Last night' : (diff == 1 ? 'Yesterday' : '${weekdayShort[t.weekday - 1]} ${t.day}');
  return '$label · ${hhmm(t)}';
}

class AlertTile extends StatelessWidget {
  const AlertTile({super.key, required this.alert});
  final GuardianAlert alert;

  @override
  Widget build(BuildContext context) {
    final color = severityColor(alert.severity);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: GlassCard(
        padding: const EdgeInsets.all(14),
        radius: 20,
        onTap: () => context.push('/alert/${alert.id}'),
        child: Row(
          children: [
            IconBubble(alert.type.icon, color: color, size: 44),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(alert.type.label.toUpperCase(), style: AppText.label.copyWith(color: color)),
                  const SizedBox(height: 2),
                  Text(alert.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.body(14, color: AppColors.textHi, weight: FontWeight.w700)),
                  const SizedBox(height: 2),
                  Text(relativeTime(alert.time), style: AppText.body(12, color: AppColors.textLow)),
                ],
              ),
            ),
            if (!alert.reviewed)
              Container(
                width: 9,
                height: 9,
                margin: const EdgeInsets.only(left: 6),
                decoration: BoxDecoration(shape: BoxShape.circle, color: color, boxShadow: [BoxShadow(color: color, blurRadius: 6)]),
              ),
            const Icon(Icons.chevron_right_rounded, color: AppColors.textLow),
          ],
        ),
      ),
    );
  }
}
