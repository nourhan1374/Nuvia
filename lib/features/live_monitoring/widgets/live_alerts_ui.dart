import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/glass_card.dart';
import '../../../core/widgets/motion.dart';
import '../logic/live_alerts.dart';
import '../state/live_alerts_provider.dart';

// ───────────────────────── Look of an alert ─────────────────────────

extension LiveAlertLevelLook on LiveAlertLevel {
  Color get color => switch (this) {
        LiveAlertLevel.info => AppColors.sky,
        LiveAlertLevel.warning => AppColors.amber,
        LiveAlertLevel.urgent => AppColors.coral,
      };

  String get label => switch (this) {
        LiveAlertLevel.info => 'Tip',
        LiveAlertLevel.warning => 'Check',
        LiveAlertLevel.urgent => 'Urgent',
      };
}

extension LiveAlertKindLook on LiveAlertKind {
  IconData get icon => switch (this) {
        LiveAlertKind.heartHigh || LiveAlertKind.heartLow => Icons.favorite_rounded,
        LiveAlertKind.breathingHigh || LiveAlertKind.breathingLow => Icons.air_rounded,
        LiveAlertKind.breathingPause => Icons.pause_circle_filled_rounded,
        LiveAlertKind.bedExit || LiveAlertKind.outOfBedLong => Icons.directions_walk_rounded,
        LiveAlertKind.airStuffy => Icons.eco_rounded,
        LiveAlertKind.roomWarm || LiveAlertKind.roomCold => Icons.thermostat_rounded,
        LiveAlertKind.humidity => Icons.water_drop_rounded,
        LiveAlertKind.signalLost => Icons.wifi_off_rounded,
      };
}

// ───────────────────────── Banner ─────────────────────────

/// Sits at the top of Home and Live. Shows the newest alert the user hasn't
/// seen, or a calm one-line status when everything is fine. Tap to open
/// tonight's alerts.
class LiveAlertBanner extends ConsumerWidget {
  const LiveAlertBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unseen = ref.watch(unseenLiveAlertsProvider);
    final total = ref.watch(liveAlertsProvider.select((l) => l.length));
    final active = ref.watch(sessionProvider.select((s) => s.active));
    final top = unseen.isEmpty ? null : unseen.first;

    return AnimatedSize(
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeOutCubic,
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 400),
        switchInCurve: Curves.easeOutBack,
        transitionBuilder: (c, a) => FadeTransition(
          opacity: a,
          child: SlideTransition(position: Tween(begin: const Offset(0, -0.15), end: Offset.zero).animate(a), child: c),
        ),
        child: top != null
            ? _AlertCard(
                key: ValueKey(top.id),
                alert: top,
                more: unseen.length - 1,
                onOpen: () => showLiveAlertsSheet(context),
                onDismiss: () => ref.read(liveAlertsProvider.notifier).markSeen(top.id),
              )
            : _StatusRow(
                key: ValueKey('status-$active'),
                text: !active
                    ? 'Live alerts start with your sleep session'
                    : total == 0
                        ? 'Live alerts on · all readings normal'
                        : 'Live alerts on · $total tonight',
                color: active ? AppColors.mint : AppColors.textLow,
                onTap: () => showLiveAlertsSheet(context),
              ),
      ),
    );
  }
}

class _AlertCard extends StatelessWidget {
  const _AlertCard({super.key, required this.alert, required this.more, required this.onOpen, required this.onDismiss});
  final LiveAlert alert;
  final int more;
  final VoidCallback onOpen, onDismiss;

  @override
  Widget build(BuildContext context) {
    final c = alert.level.color;
    return Semantics(
      liveRegion: true,
      label: '${alert.level.label} alert: ${alert.title}. ${alert.message}',
      child: GlassCard(
        onTap: onOpen,
        glow: c,
        borderColor: c.withValues(alpha: 0.55),
        padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
        radius: 20,
        gradient: LinearGradient(
          colors: [c.withValues(alpha: 0.28), c.withValues(alpha: 0.08)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        child: Row(
          children: [
            alert.level == LiveAlertLevel.urgent
                ? RippleRings(size: 48, color: c, count: 2, child: Icon(alert.kind.icon, color: c, size: 24))
                : IconBubble(alert.kind.icon, color: c, size: 44),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    Flexible(
                      child: Text(alert.title, overflow: TextOverflow.ellipsis, style: AppText.display(15.5)),
                    ),
                    const SizedBox(width: 8),
                    Text(hhmm(alert.time), style: AppText.body(11.5, color: AppColors.textLow)),
                  ]),
                  const SizedBox(height: 2),
                  Text(alert.message, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.body(12.5)),
                  if (more > 0) ...[
                    const SizedBox(height: 6),
                    ChipTag('+$more more', color: c),
                  ],
                ],
              ),
            ),
            IconButton(
              tooltip: 'Dismiss',
              onPressed: onDismiss,
              icon: const Icon(Icons.close_rounded, color: AppColors.textMid, size: 20),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatusRow extends StatelessWidget {
  const _StatusRow({super.key, required this.text, required this.color, required this.onTap});
  final String text;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: '$text. Open live alerts',
      excludeSemantics: true,
      child: Pressable(
        onTap: onTap,
        scale: 0.98,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            color: Colors.white.withValues(alpha: 0.06),
            border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
          ),
          child: Row(
            children: [
              Icon(Icons.shield_moon_rounded, color: color, size: 18),
              const SizedBox(width: 10),
              Expanded(child: Text(text, style: AppText.body(12.5, color: AppColors.textMid, weight: FontWeight.w600))),
              const Icon(Icons.chevron_right_rounded, color: AppColors.textLow, size: 20),
            ],
          ),
        ),
      ),
    );
  }
}

// ───────────────────────── Tonight's alerts ─────────────────────────

Future<void> showLiveAlertsSheet(BuildContext context) =>
    showNuviaSheet<void>(context, builder: (_) => const LiveAlertsSheet());

class LiveAlertsSheet extends ConsumerWidget {
  const LiveAlertsSheet({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final alerts = ref.watch(liveAlertsProvider);
    final notifier = ref.read(liveAlertsProvider.notifier);
    final unseen = alerts.where((a) => !a.seen).length;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SheetHandle(),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Live alerts', style: AppText.display(20)),
                    Text(
                      alerts.isEmpty ? 'Nothing tonight so far' : '${alerts.length} tonight · $unseen new',
                      style: AppText.body(12.5),
                    ),
                  ],
                ),
              ),
              CircleIconButton(
                icon: Icons.query_stats_rounded,
                tooltip: 'Your normal ranges',
                onTap: () {
                  Navigator.of(context).pop();
                  showNormalRangesSheet(context);
                },
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (alerts.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 26),
              child: Column(
                children: [
                  const IconBubble(Icons.nights_stay_rounded, color: AppColors.mint, size: 60),
                  const SizedBox(height: 12),
                  Text('All quiet', style: AppText.display(16)),
                  const SizedBox(height: 4),
                  Text(
                    'You\'ll see an alert here if a reading stays out of range.',
                    textAlign: TextAlign.center,
                    style: AppText.body(12.5),
                  ),
                ],
              ),
            )
          else
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: alerts.length,
                separatorBuilder: (_, __) => const SizedBox(height: 8),
                itemBuilder: (context, i) => FadeSlideIn(
                  delay: Duration(milliseconds: 40 * i.clamp(0, 8)),
                  child: _AlertTile(alert: alerts[i], onTap: () => notifier.markSeen(alerts[i].id)),
                ),
              ),
            ),
          if (alerts.isNotEmpty) ...[
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: OutlineButtonX(label: 'Clear all', onPressed: notifier.clear),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: GradientButton(
                    label: 'Mark all seen',
                    height: 54,
                    onPressed: unseen == 0 ? null : notifier.markAllSeen,
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 10),
          Text(
            'Alerts are estimates from mattress sensors, not a medical diagnosis.',
            textAlign: TextAlign.center,
            style: AppText.body(11, color: AppColors.textLow),
          ),
        ],
      ),
    );
  }
}

class _AlertTile extends StatelessWidget {
  const _AlertTile({required this.alert, required this.onTap});
  final LiveAlert alert;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = alert.level.color;
    return AnimatedOpacity(
      duration: const Duration(milliseconds: 300),
      opacity: alert.seen ? 0.7 : 1,
      child: GlassCard(
        onTap: onTap,
        radius: 18,
        padding: const EdgeInsets.all(12),
        borderColor: alert.seen ? null : c.withValues(alpha: 0.45),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            IconBubble(alert.kind.icon, color: c, size: 38),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    Expanded(child: Text(alert.title, style: AppText.display(14.5))),
                    if (!alert.seen)
                      Container(
                        width: 8,
                        height: 8,
                        margin: const EdgeInsets.only(left: 6),
                        decoration: BoxDecoration(color: c, shape: BoxShape.circle),
                      ),
                  ]),
                  const SizedBox(height: 2),
                  Text(alert.message, style: AppText.body(12.5)),
                  const SizedBox(height: 6),
                  Wrap(spacing: 6, runSpacing: 6, children: [
                    ChipTag(alert.level.label, color: c),
                    ChipTag(hhmm(alert.time), color: Colors.white, icon: Icons.schedule_rounded),
                    ChipTag(alert.kind.sensor, color: Colors.white),
                  ]),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ───────────────────────── Normal ranges ─────────────────────────

Future<void> showNormalRangesSheet(BuildContext context) =>
    showNuviaSheet<void>(context, builder: (_) => const NormalRangesSheet());

/// Read-only: shows the ranges the alerts use and where they come from.
/// Alerts are automatic, so there is nothing to switch or adjust here.
class NormalRangesSheet extends ConsumerWidget {
  const NormalRangesSheet({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final r = ref.watch(normalRangesProvider);
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SheetHandle(),
          const SizedBox(height: 14),
          Text('Your normal ranges', style: AppText.display(20)),
          const SizedBox(height: 2),
          Text(
            'NUVIA alerts you automatically when a reading leaves your normal range. '
            'Ranges come from your own nights, or from the dataset average until it has learned yours.',
            style: AppText.body(12.5),
          ),
          const SizedBox(height: 16),
          _RangeTile(icon: Icons.favorite_rounded, color: AppColors.adxl, label: 'Heart rate', unit: 'bpm', range: r.heart),
          _RangeTile(icon: Icons.air_rounded, color: AppColors.sky, label: 'Breathing', unit: '/min', range: r.breathing),
          _RangeTile(
            icon: Icons.thermostat_rounded,
            color: AppColors.sht,
            label: 'Room temperature',
            unit: '°C',
            range: r.temperature,
          ),
          _RangeTile(icon: Icons.water_drop_rounded, color: AppColors.teal, label: 'Humidity', unit: '%', range: r.humidity),
          _RangeTile(
            icon: Icons.eco_rounded,
            color: AppColors.sgp,
            label: 'Air (eCO₂)',
            unit: 'ppm',
            range: r.eco2,
            upperOnly: true,
          ),
          const SizedBox(height: 8),
          Text('Always on', style: AppText.display(15)),
          const SizedBox(height: 8),
          const _FixedRule(Icons.pause_circle_filled_rounded, 'Breathing pause', 'Almost no breathing for 10 s'),
          const _FixedRule(Icons.directions_walk_rounded, 'Bed exits', 'Leaving the bed, and again after 20 min away'),
          const _FixedRule(Icons.wifi_off_rounded, 'Lost signal', 'No reading for 10 s'),
          const SizedBox(height: 10),
          Text(
            'A reading must stay out of range for 15 s (60 s for the room) before it alerts. '
            'Estimates from mattress sensors, not a medical diagnosis.',
            textAlign: TextAlign.center,
            style: AppText.body(11, color: AppColors.textLow),
          ),
        ],
      ),
    );
  }
}

class _RangeTile extends StatelessWidget {
  const _RangeTile({
    required this.icon,
    required this.color,
    required this.label,
    required this.unit,
    required this.range,
    this.upperOnly = false,
  });
  final IconData icon;
  final Color color;
  final String label, unit;
  final MetricRange range;
  final bool upperOnly;

  @override
  Widget build(BuildContext context) {
    final personal = range.source == RangeSource.personal;
    final decimals = range.high < 40 && unit != 'bpm' && unit != '%' ? 1 : 0;
    String f(double v) => v.toStringAsFixed(decimals);
    final value = upperOnly ? 'up to ${f(range.high)}' : '${f(range.low)}–${f(range.high)}';
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: GlassCard(
        radius: 18,
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            IconBubble(icon, color: color, size: 38),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Expanded(
                        child: Text(label, style: AppText.body(14, color: AppColors.textHi, weight: FontWeight.w600)),
                      ),
                      Text(value, style: AppText.display(17)),
                      const SizedBox(width: 4),
                      Text(unit, style: AppText.body(11.5)),
                    ],
                  ),
                  const SizedBox(height: 6),
                  ChipTag(
                    personal ? 'From your last ${range.nights} nights' : 'Dataset average',
                    color: personal ? AppColors.mint : AppColors.lavender,
                    icon: personal ? Icons.person_rounded : Icons.groups_rounded,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FixedRule extends StatelessWidget {
  const _FixedRule(this.icon, this.title, this.detail);
  final IconData icon;
  final String title, detail;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(
          children: [
            Icon(icon, color: AppColors.lavender, size: 20),
            const SizedBox(width: 10),
            Text(title, style: AppText.body(13, color: AppColors.textHi, weight: FontWeight.w600)),
            const SizedBox(width: 8),
            Expanded(child: Text(detail, style: AppText.body(12, color: AppColors.textLow))),
          ],
        ),
      );
}
