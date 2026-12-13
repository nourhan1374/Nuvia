import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/providers.dart';
import '../../core/models/sensor_packet.dart';
import '../../core/models/sleep_night.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/visible_watch.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/glass_card.dart';
import '../../core/widgets/motion.dart';
import '../../core/widgets/sensor_chart.dart';
import 'state/live_alerts_provider.dart';
import 'state/sensor_events_provider.dart';
import 'widgets/live_alerts_ui.dart';
import 'widgets/live_sensor_info.dart';
import 'widgets/night_summary_card.dart';
import 'widgets/pressure_map.dart';
import 'widgets/sensor_widgets.dart';

/// Member 2 · Live charts for every hardware sensor in the mattress.
class LiveSensorsScreen extends ConsumerWidget {
  const LiveSensorsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selected = ref.watch(selectedSensorProvider);
    final live = watchWhileVisible(context, ref, liveWindowProvider);
    final window = live.valueOrNull ?? const <SensorPacket>[];
    final failed = live.hasError && window.isEmpty;
    // Green only while data is really streaming.
    final statusColor = failed ? AppColors.coral : (window.isEmpty ? AppColors.textLow : AppColors.mint);
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        bottom: false,
        // Phone-width column: on a wide screen (web/desktop) the charts stay
        // readable instead of stretching edge to edge.
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: kLiveMaxWidth),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Soft shadow keeps the title readable over the bright moon in the background.
                            Text(
                              'Live sensors',
                              style: AppText.display(26, weight: FontWeight.w700).copyWith(shadows: kTitleShadow),
                            ),
                            Row(children: [
                              PulsingDot(color: statusColor, size: 6),
                              Text(
                                failed
                                    ? 'Not connected'
                                    : (window.isEmpty ? 'Connecting…' : 'Streaming · ${window.last.rssi} dBm'),
                                style: AppText.body(12, color: statusColor, weight: FontWeight.w600),
                              ),
                            ]),
                          ],
                        ),
                      ),
                      const _AlertsButton(),
                    ],
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.fromLTRB(20, 12, 20, 0),
                  child: LiveAlertBanner(),
                ),
                const SizedBox(height: 14),
                _SensorSelector(selected: selected, onSelect: (i) => ref.read(selectedSensorProvider.notifier).state = i),
                const SizedBox(height: 6),
                Expanded(
                  child: failed
                      ? ConnectionErrorView(onRetry: () => ref.invalidate(liveWindowProvider))
                      : window.isEmpty
                      ? const Center(child: CircularProgressIndicator(color: AppColors.lavender))
                      : AnimatedSwitcher(
                          duration: const Duration(milliseconds: 450),
                          switchInCurve: Curves.easeOutCubic,
                          transitionBuilder: (child, a) => FadeTransition(
                            opacity: a,
                            child: SlideTransition(
                              position: Tween(begin: const Offset(0.06, 0), end: Offset.zero).animate(a),
                              child: child,
                            ),
                          ),
                          child: SingleChildScrollView(
                            key: ValueKey(selected),
                            padding: const EdgeInsets.fromLTRB(20, 8, 20, 130),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                // Summary of last night, above every tab.
                                const FadeSlideIn(child: NightSummaryCard()),
                                const SizedBox(height: 14),
                                FadeSlideIn(
                                  child: _SensorHeader(
                                    info: liveSensors[selected],
                                    status: SensorStatus.of(liveSensors[selected].id, window.last, ref.watch(normalRangesProvider)),
                                  ),
                                ),
                                const SizedBox(height: 14),
                                switch (selected) {
                                  0 => _AdxlPanel(window: window),
                                  1 => _FsrPanel(window: window),
                                  2 => _MicPanel(window: window),
                                  3 => _ShtPanel(window: window),
                                  _ => _SgpPanel(window: window),
                                },
                              ],
                            ),
                          ),
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Widest the Live screen gets on a big screen.
const kLiveMaxWidth = 640.0;

const kTitleShadow = [Shadow(color: Color(0x990E1352), blurRadius: 12)];

/// Opens tonight's live alerts; the badge counts the ones not seen yet.
class _AlertsButton extends ConsumerWidget {
  const _AlertsButton();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unseen = ref.watch(unseenLiveAlertsProvider.select((l) => l.length));
    return CircleIconButton(
      icon: Icons.shield_moon_rounded,
      tooltip: 'Live alerts',
      badge: unseen,
      onTap: () => showLiveAlertsSheet(context),
    );
  }
}

class _SensorSelector extends StatelessWidget {
  const _SensorSelector({required this.selected, required this.onSelect});
  final int selected;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 46,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        itemCount: liveSensors.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, i) {
          final s = liveSensors[i];
          final on = i == selected;
          return Pressable(
            onTap: () => onSelect(i),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 350),
              curve: Curves.easeOutCubic,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(23),
                color: on ? s.color : Colors.white.withValues(alpha: 0.1),
                boxShadow: on ? [BoxShadow(color: s.color.withValues(alpha: 0.55), blurRadius: 16, spreadRadius: -2)] : null,
              ),
              child: Row(
                children: [
                  Icon(s.icon, size: 18, color: on ? AppColors.bgDeep : s.color),
                  const SizedBox(width: 6),
                  Text(
                    s.name,
                    style: AppText.body(13, weight: FontWeight.w600, color: on ? AppColors.bgDeep : Colors.white),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _SensorHeader extends StatefulWidget {
  const _SensorHeader({required this.info, required this.status});
  final SensorInfo info;
  final SensorStatus status;

  @override
  State<_SensorHeader> createState() => _SensorHeaderState();
}

class _SensorHeaderState extends State<_SensorHeader> {
  bool _details = false; // hardware details (part, bus, rate) are for engineers, hidden by default

  @override
  Widget build(BuildContext context) {
    final info = widget.info;
    final status = widget.status;
    return GlassCard(
      glow: info.color,
      child: Row(
        children: [
          RippleRings(
            size: 74,
            color: info.color,
            count: 2,
            child: Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: info.color,
                boxShadow: [BoxShadow(color: info.color.withValues(alpha: 0.6), blurRadius: 16)],
              ),
              child: Icon(info.icon, color: AppColors.bgDeep, size: 24),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(info.name, style: AppText.display(20)),
                Text(info.role, style: AppText.body(12.5)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 300),
                      // scaleDown: a long status shrinks a little on a narrow phone instead of overflowing.
                      child: FittedBox(
                        key: ValueKey(status.label),
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: ChipTag(status.label, color: status.color, icon: status.icon),
                      ),
                    ),
                    if (_details) ...[
                      ChipTag(info.part, color: Colors.white),
                      ChipTag(info.bus, color: Colors.white),
                      ChipTag(info.rate, color: Colors.white),
                    ],
                  ],
                ),
              ],
            ),
          ),
          Tooltip(
            message: _details ? 'Hide sensor details' : 'Sensor details',
            child: IconButton(
              visualDensity: VisualDensity.compact,
              onPressed: () => setState(() => _details = !_details),
              icon: Icon(_details ? Icons.info_rounded : Icons.info_outline_rounded, color: AppColors.textLow, size: 20),
            ),
          ),
        ],
      ),
    );
  }
}

/// A titled chart card with the current value on the right.
class _ChartCard extends StatelessWidget {
  const _ChartCard({required this.title, required this.subtitle, required this.child, this.trailing, this.legend});
  final String title, subtitle;
  final Widget child;
  final Widget? trailing;
  final List<Widget>? legend;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: GlassCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: AppText.display(15.5)),
                      Text(subtitle, style: AppText.body(11.5, color: AppColors.textLow)),
                    ],
                  ),
                ),
                if (trailing != null) trailing!,
              ],
            ),
            if (legend != null) ...[
              const SizedBox(height: 10),
              Wrap(spacing: 14, children: legend!),
            ],
            const SizedBox(height: 14),
            child,
          ],
        ),
      ),
    );
  }
}

String _ago(int i, int n) {
  final s = n - 1 - i;
  return s == 0 ? 'now' : '-${s}s';
}

String Function(int) _nightLabel(SleepNight night) => (i) => hhmm(night.bedtime.add(Duration(minutes: i * 10)));

// ───────────────────────── ADXL355 ─────────────────────────

class _AdxlPanel extends ConsumerWidget {
  const _AdxlPanel({required this.window});
  final List<SensorPacket> window;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final accel = watchWhileVisible(context, ref, accelProvider).valueOrNull ?? const <Accel>[];
    final ranges = ref.watch(normalRangesProvider);
    final r = window.last;
    final n = window.length;
    return Column(
      children: [
        FadeSlideIn(
          delay: stagger(1),
          child: _ChartCard(
            title: 'Raw acceleration',
            subtitle: '3 axes · 50 Hz · gravity removed · last 4 s',
            legend: const [LegendDot('X', AppColors.sky), LegendDot('Y', AppColors.mint), LegendDot('Z', AppColors.coral)],
            trailing: accel.isEmpty
                ? null
                : Text(
                    'z ${accel.last.z.toStringAsFixed(1)} mg',
                    style: AppText.body(12, color: AppColors.coral, weight: FontWeight.w600),
                  ),
            child: SensorLineChart(
              height: 170,
              unit: 'mg',
              curved: false,
              series: [
                ChartSeries('X', accel.map((a) => a.x).toList(), AppColors.sky, fill: false),
                ChartSeries('Y', accel.map((a) => a.y).toList(), AppColors.mint, fill: false),
                ChartSeries('Z', accel.map((a) => a.z).toList(), AppColors.coral, fill: false),
              ],
            ),
          ),
        ),
        FadeSlideIn(
          delay: stagger(2),
          child: _ChartCard(
            title: 'Heart rate',
            subtitle: 'Last 60 s · shaded: ${ranges.heart.whose} ${ranges.heart.low.round()}–${ranges.heart.high.round()} bpm',
            trailing: BigReading(value: r.heartRate, unit: 'bpm', size: 26, color: AppColors.coral),
            child: SensorLineChart(
              unit: 'bpm',
              band: (ranges.heart.low, ranges.heart.high),
              xLabel: (i) => _ago(i, n),
              series: [ChartSeries('HR', window.map((e) => e.heartRate).toList(), AppColors.coral)],
            ),
          ),
        ),
        FadeSlideIn(
          delay: stagger(3),
          child: _ChartCard(
            title: 'Breathing rate',
            subtitle: 'Last 60 s · shaded: ${ranges.breathing.whose} ${ranges.breathing.low.round()}–${ranges.breathing.high.round()} /min',
            trailing: BigReading(value: r.respiration, unit: '/min', decimals: 1, size: 26, color: AppColors.sky),
            child: SensorLineChart(
              unit: '/min',
              band: (ranges.breathing.low, ranges.breathing.high),
              xLabel: (i) => _ago(i, n),
              series: [ChartSeries('RR', window.map((e) => e.respiration).toList(), AppColors.sky)],
            ),
          ),
        ),
        FadeSlideIn(
          delay: stagger(4),
          child: _ChartCard(
            title: 'Body movement',
            subtitle: 'Acceleration RMS per second · ${r.restLabel}',
            trailing: BigReading(value: r.accelRms, unit: 'mg', decimals: 1, size: 26, color: AppColors.lilac),
            child: SensorLineChart(
              unit: 'mg',
              minY: 0,
              threshold: 10,
              thresholdLabel: 'restless',
              xLabel: (i) => _ago(i, n),
              series: [ChartSeries('RMS', window.map((e) => e.accelRms).toList(), AppColors.lilac)],
            ),
          ),
        ),
      ],
    );
  }
}

// ───────────────────────── FSR ─────────────────────────

class _FsrPanel extends StatelessWidget {
  const _FsrPanel({required this.window});
  final List<SensorPacket> window;

  @override
  Widget build(BuildContext context) {
    final r = window.last;
    final n = window.length;
    return Column(
      children: [
        FadeSlideIn(
          delay: stagger(1),
          child: _ChartCard(
            title: 'Pressure map',
            subtitle: 'Where your body presses on the mattress right now',
            trailing: ChipTag(r.occupied ? 'In bed' : 'Empty', color: r.occupied ? AppColors.mint : AppColors.coral),
            child: PressureMap(values: r.fsrMmHg),
          ),
        ),
        FadeSlideIn(
          delay: stagger(1),
          child: _ChartCard(
            title: 'Pressure per zone',
            subtitle: '${kFsrZones.length} pressure sensors · peak ${r.peakPressure.toStringAsFixed(1)} mmHg',
            child: SensorBarChart(
              values: r.fsrMmHg,
              labels: [for (final z in kFsrZones) z.replaceFirst(' ', '\n')],
              color: AppColors.fsr,
              maxY: 30,
              unit: 'mmHg',
            ),
          ),
        ),
        FadeSlideIn(
          delay: stagger(2),
          child: _ChartCard(
            title: 'Body pressure',
            subtitle: 'Average over all zones · last 60 s',
            trailing: BigReading(value: r.bodyPressure, unit: 'mmHg', decimals: 1, size: 26, color: AppColors.fsr),
            child: SensorLineChart(
              unit: 'mmHg',
              minY: 0,
              threshold: kOccupiedPressureMmHg,
              thresholdLabel: 'occupied',
              xLabel: (i) => _ago(i, n),
              series: [ChartSeries('Pressure', window.map((e) => e.bodyPressure).toList(), AppColors.fsr)],
            ),
          ),
        ),
        FadeSlideIn(
          delay: stagger(3),
          child: _ChartCard(
            title: 'Left / right balance',
            subtitle: 'Where your weight rests on the mattress',
            child: BalanceBar(balance: r.balance),
          ),
        ),
        FadeSlideIn(
          delay: stagger(4),
          child: GlassCard(
            child: Row(
              children: [
                const IconBubble(Icons.directions_walk_rounded, color: AppColors.fsr, size: 44),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Bed exits tonight', style: AppText.body(12.5)),
                      Text('${r.bedExits}', style: AppText.display(22)),
                      // Under the count, not beside it: on a phone the side text squeezed the column.
                      Text(
                        'Counted when pressure drops below ${kOccupiedPressureMmHg.toStringAsFixed(0)} mmHg',
                        style: AppText.body(11, color: AppColors.textLow),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

// ───────────────────────── INMP441 ─────────────────────────

class _MicPanel extends ConsumerWidget {
  const _MicPanel({required this.window});
  final List<SensorPacket> window;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final r = window.last;
    final n = window.length;
    final night = ref.watch(historyProvider).first;
    final events = ref.watch(soundEventsProvider);
    return Column(
      children: [
        FadeSlideIn(
          delay: stagger(1),
          child: GlassCard(
            padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 12),
            child: Row(
              children: [
                _Counter(lead: Equalizer(active: r.snoringNow, color: AppColors.mic), value: r.snoreCount, label: r.snoringNow ? 'Snoring now' : 'Snores'),
                Container(width: 1, height: 60, color: Colors.white12),
                _Counter(lead: const Icon(Icons.sick_rounded, color: AppColors.mic, size: 30), value: r.coughCount, label: 'Coughs'),
                Container(width: 1, height: 60, color: Colors.white12),
                _Counter(lead: const Icon(Icons.graphic_eq_rounded, color: AppColors.mic, size: 30), value: r.soundDb.round(), label: 'dB now'),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        FadeSlideIn(
          delay: stagger(2),
          child: _ChartCard(
            title: 'Sound level',
            subtitle: 'Last 60 s',
            trailing: BigReading(value: r.soundDb, unit: 'dB', size: 26, color: AppColors.mic),
            child: SensorLineChart(
              unit: 'dB',
              minY: 25,
              maxY: 75,
              threshold: 45,
              thresholdLabel: 'snore level',
              xLabel: (i) => _ago(i, n),
              series: [ChartSeries('dB', window.map((e) => e.soundDb).toList(), AppColors.mic)],
            ),
          ),
        ),
        FadeSlideIn(
          delay: stagger(3),
          child: _ChartCard(
            title: 'Tonight\'s sounds',
            subtitle: 'Snoring spells and coughs since the app opened',
            child: _SoundEventList(events: events),
          ),
        ),
        FadeSlideIn(
          delay: stagger(4),
          child: _ChartCard(
            title: 'Last night',
            subtitle: 'Average sound every 10 minutes',
            child: SensorLineChart(
              unit: 'dB',
              animate: true,
              threshold: 45,
              xLabel: _nightLabel(night),
              series: [ChartSeries('dB', night.soundDb, AppColors.mic)],
            ),
          ),
        ),
      ],
    );
  }
}

class _SoundEventList extends StatelessWidget {
  const _SoundEventList({required this.events});
  final List<SoundEvent> events;

  static const _shown = 6;

  @override
  Widget build(BuildContext context) {
    if (events.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Text('Nothing yet. Snoring and coughs will show up here with their time.', style: AppText.body(12.5)),
      );
    }
    return Column(
      children: [
        for (final e in events.take(_shown))
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(
              children: [
                IconBubble(
                  e.kind == SoundEventKind.cough ? Icons.sick_rounded : Icons.bedtime_rounded,
                  color: AppColors.mic,
                  size: 30,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    e.kind == SoundEventKind.cough ? 'Cough' : 'Started snoring',
                    style: AppText.body(13, color: Colors.white, weight: FontWeight.w600),
                  ),
                ),
                Text(hhmm(e.time), style: AppText.body(12, color: AppColors.textLow)),
              ],
            ),
          ),
        if (events.length > _shown)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text('+${events.length - _shown} earlier', style: AppText.body(11.5, color: AppColors.textLow)),
          ),
      ],
    );
  }
}

class _Counter extends StatelessWidget {
  const _Counter({required this.lead, required this.value, required this.label});
  final Widget lead;
  final int value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          SizedBox(height: 36, child: Center(child: lead)),
          const SizedBox(height: 6),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 300),
            transitionBuilder: (c, a) => SlideTransition(
              position: Tween(begin: const Offset(0, 0.5), end: Offset.zero).animate(a),
              child: FadeTransition(opacity: a, child: c),
            ),
            child: Text('$value', key: ValueKey(value), style: AppText.display(22)),
          ),
          Text(label, style: AppText.body(11)),
        ],
      ),
    );
  }
}

// ───────────────────────── SHT31 ─────────────────────────

class _ShtPanel extends ConsumerWidget {
  const _ShtPanel({required this.window});
  final List<SensorPacket> window;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final r = window.last;
    final n = window.length;
    final night = ref.watch(historyProvider).first;
    final ranges = ref.watch(normalRangesProvider);
    final t = ranges.temperature, h = ranges.humidity;
    String f(double v) => v.toStringAsFixed(0);
    final tempNote = r.temperature > t.high
        ? 'A little warm. ${_cap(t.whose)} range is ${f(t.low)}–${f(t.high)}°C.'
        : r.temperature < t.low
            ? 'A little cold. ${_cap(t.whose)} range is ${f(t.low)}–${f(t.high)}°C.'
            : 'Comfortable: inside ${t.whose} ${f(t.low)}–${f(t.high)}°C.';
    return Column(
      children: [
        FadeSlideIn(
          delay: stagger(1),
          child: GlassCard(
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    ArcGauge(
                      value: r.temperature,
                      min: 15,
                      max: 30,
                      label: 'Temperature',
                      unit: '°C',
                      colors: const [AppColors.sky, AppColors.mint, AppColors.amber, AppColors.coral],
                    ),
                    WaterFill(percent: r.humidity, size: 112),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  tempNote,
                  textAlign: TextAlign.center,
                  style: AppText.body(12.5),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        FadeSlideIn(
          delay: stagger(2),
          child: _ChartCard(
            title: 'Temperature',
            subtitle: 'Last 60 s · shaded: ${t.whose} ${f(t.low)}–${f(t.high)}°C',
            trailing: BigReading(value: r.temperature, unit: '°C', decimals: 1, size: 24, color: AppColors.sht),
            child: SensorLineChart(
              unit: '°C',
              band: (t.low, t.high),
              xLabel: (i) => _ago(i, n),
              series: [ChartSeries('Temp', window.map((e) => e.temperature).toList(), AppColors.sht)],
            ),
          ),
        ),
        FadeSlideIn(
          delay: stagger(3),
          child: _ChartCard(
            title: 'Humidity',
            subtitle: 'Last 60 s · shaded: ${h.whose} ${f(h.low)}–${f(h.high)} %',
            trailing: BigReading(value: r.humidity, unit: '%', decimals: 1, size: 24, color: AppColors.teal),
            child: SensorLineChart(
              unit: '%',
              band: (h.low, h.high),
              xLabel: (i) => _ago(i, n),
              series: [ChartSeries('RH', window.map((e) => e.humidity).toList(), AppColors.teal)],
            ),
          ),
        ),
        FadeSlideIn(
          delay: stagger(4),
          child: _ChartCard(
            title: 'Last night',
            subtitle: 'Every 10 minutes in bed',
            legend: const [LegendDot('Temperature °C', AppColors.sht), LegendDot('Humidity ÷ 2', AppColors.teal)],
            child: SensorLineChart(
              animate: true,
              xLabel: _nightLabel(night),
              series: [
                ChartSeries('°C', night.temperature, AppColors.sht, fill: false),
                ChartSeries('%RH/2', night.humidity.map((h) => h / 2).toList(), AppColors.teal, fill: false),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

// ───────────────────────── SGP30 ─────────────────────────

class _SgpPanel extends ConsumerWidget {
  const _SgpPanel({required this.window});
  final List<SensorPacket> window;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final r = window.last;
    final n = window.length;
    final night = ref.watch(historyProvider).first;
    final color = r.tvoc < 220 ? AppColors.mint : (r.tvoc < 660 ? AppColors.amber : AppColors.coral);
    final co2 = ref.watch(normalRangesProvider).eco2;
    return Column(
      children: [
        FadeSlideIn(
          delay: stagger(1),
          child: GlassCard(
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    ArcGauge(
                      size: 130, // two side by side must fit a 360 px phone
                      value: r.tvoc.toDouble(),
                      min: 0,
                      max: 1000,
                      label: 'TVOC',
                      unit: '',
                      decimals: 0,
                      colors: const [AppColors.mint, AppColors.amber, AppColors.coral],
                    ),
                    ArcGauge(
                      size: 130, // two side by side must fit a 360 px phone
                      value: r.eco2.toDouble(),
                      min: 400,
                      max: 2000,
                      label: 'eCO₂ ppm',
                      unit: '',
                      decimals: 0,
                      colors: const [AppColors.sky, AppColors.amber, AppColors.coral],
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                ChipTag('Air quality: ${r.airLabel}', color: color, icon: Icons.eco_rounded),
                const SizedBox(height: 8),
                Text(
                  'Stale or polluted air can trigger asthma and make breathing harder at night. '
                  'This tab measures the air; it does not diagnose asthma.',
                  textAlign: TextAlign.center,
                  style: AppText.body(11.5, color: AppColors.textLow),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        FadeSlideIn(
          delay: stagger(2),
          child: _ChartCard(
            title: 'TVOC',
            subtitle: 'Total volatile organic compounds · ppb',
            trailing: BigReading(value: r.tvoc.toDouble(), unit: 'ppb', size: 24, color: AppColors.sgp),
            child: SensorLineChart(
              unit: 'ppb',
              threshold: 220,
              thresholdLabel: 'good < 220',
              xLabel: (i) => _ago(i, n),
              series: [ChartSeries('TVOC', window.map((e) => e.tvoc.toDouble()).toList(), AppColors.sgp)],
            ),
          ),
        ),
        FadeSlideIn(
          delay: stagger(3),
          child: _ChartCard(
            title: 'eCO₂',
            subtitle: 'Equivalent CO₂ · ppm',
            trailing: BigReading(value: r.eco2.toDouble(), unit: 'ppm', size: 24, color: AppColors.sky),
            child: SensorLineChart(
              unit: 'ppm',
              threshold: co2.high,
              thresholdLabel: 'ventilate > ${co2.high.round()}',
              xLabel: (i) => _ago(i, n),
              series: [ChartSeries('eCO2', window.map((e) => e.eco2.toDouble()).toList(), AppColors.sky)],
            ),
          ),
        ),
        FadeSlideIn(
          delay: stagger(4),
          child: _ChartCard(
            title: 'Last night',
            subtitle: 'Air builds up in a closed room overnight',
            legend: const [LegendDot('TVOC ppb', AppColors.sgp), LegendDot('eCO₂ ÷ 4', AppColors.sky)],
            child: SensorLineChart(
              animate: true,
              xLabel: _nightLabel(night),
              series: [
                ChartSeries('TVOC', night.tvoc, AppColors.sgp, fill: false),
                ChartSeries('eCO2/4', night.eco2.map((v) => v / 4).toList(), AppColors.sky, fill: false),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

String _cap(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);
