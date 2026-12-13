import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/providers.dart';
import '../../core/models/sensor_packet.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/visible_watch.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/glass_card.dart';
import '../../core/widgets/mattress_scene.dart';
import '../../core/widgets/motion.dart';
import '../../core/widgets/sensor_chart.dart';
import 'live_sensors_screen.dart' show kLiveMaxWidth;
import 'widgets/live_alerts_ui.dart';
import 'widgets/mode_spotlight.dart';
import 'widgets/sensor_widgets.dart';

/// The latest live packets, or an empty list while waiting.
List<SensorPacket> _window(BuildContext context, WidgetRef ref) =>
    watchWhileVisible(context, ref, liveWindowProvider).valueOrNull ?? const <SensorPacket>[];

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Only rebuilds when the connection state changes (waiting / error / live),
    // not on every new packet: the live cards below listen for those themselves.
    final state = ref.watch(liveWindowProvider.select((a) {
      final w = a.valueOrNull;
      if (w != null && w.isNotEmpty) return 2;
      return a.hasError ? 1 : 0;
    }));
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        bottom: false,
        // Same phone-width column as the Live screen on wide screens.
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: kLiveMaxWidth),
            child: switch (state) {
              2 => const _Dashboard(),
              1 => ConnectionErrorView(onRetry: () => ref.invalidate(liveWindowProvider)),
              _ => const _Connecting(),
            },
          ),
        ),
      ),
    );
  }
}

class _Dashboard extends StatelessWidget {
  const _Dashboard();

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 130),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const FadeSlideIn(child: _Header()),
          const SizedBox(height: 14),
          const FadeSlideIn(child: LiveAlertBanner()),
          const SizedBox(height: 14),
          FadeSlideIn(delay: stagger(1), child: const _HeroCard()),
          const SizedBox(height: 14),
          FadeSlideIn(delay: stagger(2), child: const _ScheduleToggles()),
          const SizedBox(height: 14),
          FadeSlideIn(delay: stagger(3), child: const ModeSpotlight()),
          FadeSlideIn(
            delay: stagger(4),
            child: SectionHeader('Live sensors', action: 'See all', onAction: () => context.go('/live')),
          ),
          FadeSlideIn(delay: stagger(5), child: const _SensorList()),
          FadeSlideIn(delay: stagger(6), child: const SectionHeader('Tonight so far')),
          FadeSlideIn(delay: stagger(7), child: const _TonightRow()),
          const SizedBox(height: 18),
          Text(
            'Values are estimates from mattress sensors and are not a medical diagnosis.',
            textAlign: TextAlign.center,
            style: AppText.body(11.5, color: AppColors.textLow),
          ),
        ],
      ),
    );
  }
}

class _Header extends ConsumerWidget {
  const _Header();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Rebuilds only when the Wi-Fi strength changes.
    final rssi = ref.watch(liveWindowProvider.select((a) {
      final w = a.valueOrNull;
      return w == null || w.isEmpty ? 0 : w.last.rssi;
    }));
    final user = ref.watch(userProvider);
    final unread = ref.watch(unreadAlertsProvider);
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Welcome ${user.firstName}', style: AppText.display(26, weight: FontWeight.w700)),
              Text('How are you feeling today?', style: AppText.body(13.5)),
              const SizedBox(height: 4),
              Row(children: [
                const PulsingDot(color: AppColors.mint, size: 6),
                Text('Mattress live · $rssi dBm', style: AppText.body(11.5, color: AppColors.mint, weight: FontWeight.w600)),
              ]),
            ],
          ),
        ),
        CircleIconButton(icon: Icons.notifications_rounded, badge: unread, onTap: () => context.push('/notifications')),
        const SizedBox(width: 10),
        Pressable(
          onTap: () => context.push('/profile'),
          child: Container(
            width: 46,
            height: 46,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: AppColors.dream,
              border: Border.all(color: Colors.white, width: 2),
            ),
            child: Text(user.initials, style: AppText.display(15, color: Colors.white)),
          ),
        ),
      ],
    );
  }
}

class _HeroCard extends ConsumerWidget {
  const _HeroCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final w = _window(context, ref);
    if (w.isEmpty) return const SizedBox.shrink();
    final r = w.last;
    final session = ref.watch(sessionProvider);
    final elapsed = session.startedAt == null ? Duration.zero : DateTime.now().difference(session.startedAt!);
    final status = !session.active
        ? 'Not tracking'
        : !r.occupied
            ? 'Bed is empty'
            : r.movement > 0.5
                ? 'Turning over'
                : r.snoringNow
                    ? 'Light snoring'
                    : 'Sleeping soundly';

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: LinearGradient(
          colors: [const Color(0xFF3A49D0).withValues(alpha: 0.9), const Color(0xFF2531A3).withValues(alpha: 0.9)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
        boxShadow: [BoxShadow(color: AppColors.bgDeep.withValues(alpha: 0.5), blurRadius: 30, offset: const Offset(0, 14))],
      ),
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 400),
                      child: Text(status, key: ValueKey(status), style: AppText.display(18)),
                    ),
                    Text(
                      session.active
                          ? 'In bed ${elapsed.inHours}h ${two(elapsed.inMinutes % 60)}m ${two(elapsed.inSeconds % 60)}s'
                          : 'Start a session when you lie down',
                      style: AppText.body(12.5),
                    ),
                  ],
                ),
              ),
              ChipTag(session.active ? 'LIVE' : 'PAUSED', color: session.active ? AppColors.mint : AppColors.textLow, icon: Icons.circle),
            ],
          ),
          const SizedBox(height: 6),
          MattressScene(breathsPerMin: r.respiration, heartRate: r.heartRate, active: session.active),
          const SizedBox(height: 4),
          Row(
            children: [
              _HeroStat(icon: Icons.favorite_rounded, color: AppColors.adxl, value: r.heartRate, unit: 'bpm', label: 'Heart rate'),
              _HeroStat(icon: Icons.air_rounded, color: AppColors.sky, value: r.respiration, unit: '/min', label: 'Breathing'),
              _HeroStat(icon: Icons.touch_app_rounded, color: AppColors.fsr, value: r.bodyPressure, unit: 'mmHg', label: 'Body pressure'),
            ],
          ),
          const SizedBox(height: 14),
          _SessionButton(active: session.active, onTap: () => ref.read(sessionProvider.notifier).toggle()),
        ],
      ),
    );
  }
}

class _HeroStat extends StatelessWidget {
  const _HeroStat({required this.icon, required this.color, required this.value, required this.unit, required this.label});
  final IconData icon;
  final Color color;
  final double value;
  final String unit, label;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Icon(icon, color: color, size: 18),
          const SizedBox(height: 4),
          BigReading(value: value, unit: unit, size: 20),
          Text(label, textAlign: TextAlign.center, style: AppText.body(11, color: AppColors.textLow)),
        ],
      ),
    );
  }
}

class _SessionButton extends StatelessWidget {
  const _SessionButton({required this.active, required this.onTap});
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 450),
        curve: Curves.easeOutCubic,
        height: 52,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          color: active ? Colors.white.withValues(alpha: 0.1) : Colors.white,
          border: Border.all(color: active ? Colors.white24 : Colors.transparent),
        ),
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 300),
          child: Row(
            key: ValueKey(active),
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(active ? Icons.stop_rounded : Icons.play_arrow_rounded, color: active ? Colors.white : AppColors.bg),
              const SizedBox(width: 8),
              Text(
                active ? 'End sleep session' : 'Start sleep session',
                style: AppText.button.copyWith(color: active ? Colors.white : AppColors.bg),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ScheduleToggles extends ConsumerWidget {
  const _ScheduleToggles();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(scheduleProvider);
    final bedOn = ref.watch(bedtimeReminderOnProvider);
    final alarmOn = ref.watch(alarmOnProvider);
    // Bedtime and alarm side by side in one card.
    return GlassCard(
      padding: EdgeInsets.zero,
      radius: 20,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: _ToggleHalf(
                icon: Icons.bedtime_rounded,
                title: 'Bedtime',
                time: tod(s.bedtime),
                value: bedOn,
                color: AppColors.lilac,
                onChanged: (v) => ref.read(bedtimeReminderOnProvider.notifier).state = v,
              ),
            ),
            Container(width: 1, color: Colors.white.withValues(alpha: 0.10)),
            Expanded(
              child: _ToggleHalf(
                icon: Icons.alarm_rounded,
                title: 'Alarm',
                time: tod(s.wake),
                value: alarmOn,
                color: AppColors.amber,
                onChanged: (v) => ref.read(alarmOnProvider.notifier).state = v,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ToggleHalf extends StatelessWidget {
  const _ToggleHalf({
    required this.icon,
    required this.title,
    required this.time,
    required this.value,
    required this.color,
    required this.onChanged,
  });
  final IconData icon;
  final String title, time;
  final bool value;
  final Color color;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return AnimatedOpacity(
      duration: const Duration(milliseconds: 300),
      opacity: value ? 1 : 0.65,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 4, 12),
        child: Row(
          children: [
            Icon(icon, color: color, size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: AppText.body(12.5)),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(time, style: AppText.display(19)),
                  ),
                ],
              ),
            ),
            Transform.scale(
              scale: 0.75,
              child: Switch(value: value, onChanged: onChanged),
            ),
          ],
        ),
      ),
    );
  }
}

class _SensorList extends ConsumerWidget {
  const _SensorList();

  // Short, friendly names for the list (same order as kSensors).
  static const _names = ['Heart & breathing', 'Body pressure', 'Sound', 'Room', 'Air quality'];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final window = _window(context, ref);
    if (window.isEmpty) return const SizedBox.shrink();
    final r = window.last;
    final rows = [
      (window.map((e) => e.heartRate).toList(), '${r.heartRate.round()}', 'bpm', 'Heart rate'),
      (window.map((e) => e.bodyPressure).toList(), r.bodyPressure.toStringAsFixed(1), 'mmHg', r.occupied ? 'In bed' : 'Empty'),
      (window.map((e) => e.soundDb).toList(), '${r.soundDb.round()}', 'dB', r.snoringNow ? 'Snoring' : 'Quiet'),
      (window.map((e) => e.temperature).toList(), r.temperature.toStringAsFixed(1), '°C', '${r.humidity.round()}% humidity'),
      (window.map((e) => e.tvoc.toDouble()).toList(), '${r.tvoc}', 'ppb', r.airLabel),
    ];
    void open(int i) {
      ref.read(selectedSensorProvider.notifier).state = i;
      context.go('/live');
    }

    return GlassCard(
      padding: EdgeInsets.zero,
      radius: 20,
      child: Column(
        children: [
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0) Container(height: 1, color: Colors.white.withValues(alpha: 0.10)),
            _SensorRow(
              name: _names[i],
              color: kSensors[i].color,
              values: rows[i].$1,
              value: rows[i].$2,
              unit: rows[i].$3,
              caption: rows[i].$4,
              onTap: () => open(i),
            ),
          ],
        ],
      ),
    );
  }
}

class _SensorRow extends StatelessWidget {
  const _SensorRow({
    required this.name,
    required this.color,
    required this.values,
    required this.value,
    required this.unit,
    required this.caption,
    required this.onTap,
  });
  final String name;
  final Color color;
  final List<double> values;
  final String value, unit, caption;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: '$name, $value $unit, $caption. Open live view',
      excludeSemantics: true,
      child: Pressable(
        onTap: onTap,
        scale: 0.98,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Container(width: 9, height: 9, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name, overflow: TextOverflow.ellipsis, style: AppText.body(14.5, color: AppColors.textHi, weight: FontWeight.w600)),
                    Text(caption, overflow: TextOverflow.ellipsis, style: AppText.body(12.5)),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(width: 50, child: Sparkline(values: values, color: color, height: 22)),
              const SizedBox(width: 8),
              ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 72),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.end,
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(value, style: AppText.display(18)),
                    const SizedBox(width: 3),
                    Text(unit, style: AppText.body(12, weight: FontWeight.w500)),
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

class _TonightRow extends ConsumerWidget {
  const _TonightRow();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final w = _window(context, ref);
    if (w.isEmpty) return const SizedBox.shrink();
    final r = w.last;
    Widget stat(Widget lead, String value, String label, String sensor) => Expanded(
          child: Column(
            children: [
              SizedBox(height: 34, child: Center(child: lead)),
              const SizedBox(height: 6),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 300),
                transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
                child: Text(value, key: ValueKey(value), style: AppText.display(20)),
              ),
              Text(label, style: AppText.body(11, color: Colors.white, weight: FontWeight.w500)),
              Text(sensor, style: AppText.body(11, color: AppColors.textLow)),
            ],
          ),
        );
    return GlassCard(
      child: Row(
        children: [
          stat(Equalizer(active: r.snoringNow, color: AppColors.mic), '${r.snoreCount}', 'Snores', sensorLabel('INMP441')),
          stat(const Icon(Icons.sick_rounded, color: AppColors.mic, size: 26), '${r.coughCount}', 'Coughs', sensorLabel('INMP441')),
          stat(const Icon(Icons.directions_walk_rounded, color: AppColors.fsr, size: 26), '${r.bedExits}', 'Bed exits', sensorLabel('FSR')),
          stat(const Icon(Icons.waves_rounded, color: AppColors.adxl, size: 26), r.restLabel, 'Movement', sensorLabel('ADXL355')),
        ],
      ),
    );
  }
}

/// Shown while waiting for the first packet from the mattress: the idle bed
/// (LED blinking blue) and a short "connecting" message with loading dots.
class _Connecting extends StatelessWidget {
  const _Connecting();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 40),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(width: 260, child: MattressScene(active: false)),
            const SizedBox(height: 10),
            Text('Connecting to your mattress', textAlign: TextAlign.center, style: AppText.display(17)),
            const SizedBox(height: 12),
            const _LoadingDots(),
          ],
        ),
      ),
    );
  }
}

/// Three dots that fade in turn.
class _LoadingDots extends StatefulWidget {
  const _LoadingDots();

  @override
  State<_LoadingDots> createState() => _LoadingDotsState();
}

class _LoadingDotsState extends State<_LoadingDots> with SingleTickerProviderStateMixin, LoopingAnimation {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1200));

  @override
  AnimationController get loop => _c;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < 3; i++)
            Builder(builder: (context) {
              final k = (_c.value - i * 0.17) % 1;
              final on = 1 - (k * 2 - 0.8).abs().clamp(0.0, 1.0); // peaks once per loop
              return Container(
                width: 8,
                height: 8,
                margin: const EdgeInsets.symmetric(horizontal: 4),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.lavender.withValues(alpha: 0.25 + 0.75 * on),
                ),
              );
            }),
        ],
      ),
    );
  }
}
