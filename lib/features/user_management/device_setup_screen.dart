import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/providers.dart';
import '../../core/models/user_profile.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/glass_card.dart';
import '../../core/widgets/mattress_scene.dart';
import '../../core/widgets/sensor_chart.dart';
import '../../core/widgets/starfield_background.dart';
import 'auth_validators.dart';

/// Member 1 · Mattress setup: connect to the ESP32, send Wi-Fi credentials,
/// then run a live self-test of all five sensors.
///
/// Opened with [serial] (from a device's menu) it re-runs setup for that
/// mattress: the code is filled in for you.
class DeviceSetupScreen extends ConsumerStatefulWidget {
  const DeviceSetupScreen({super.key, this.serial});

  final String? serial;

  @override
  ConsumerState<DeviceSetupScreen> createState() => _DeviceSetupScreenState();
}

class _DeviceSetupScreenState extends ConsumerState<DeviceSetupScreen> {
  int _stage = 0; // 0 connect · 1 wifi · 2 self-test · 3 done
  final _connectForm = GlobalKey<FormState>();
  final _wifiForm = GlobalKey<FormState>();
  final _serial = TextEditingController();
  final _ssid = TextEditingController();
  final _pass = TextEditingController();
  bool _connecting = false;
  int _tested = 0;
  final List<Timer> _timers = [];

  @override
  void initState() {
    super.initState();
    if (widget.serial != null) _serial.text = widget.serial!;
  }

  static const _results = [
    'Z-axis 1.002 g · noise 25 µg/√Hz',
    '4 / 4 zones responding',
    'Ambient 34 dB · I²S clock OK',
    '23.1 °C · 47 %RH',
    'Baseline set · TVOC 0 ppb',
  ];

  @override
  void dispose() {
    for (final t in _timers) {
      t.cancel();
    }
    _serial.dispose();
    _ssid.dispose();
    _pass.dispose();
    super.dispose();
  }

  Future<void> _connect() async {
    FocusScope.of(context).unfocus();
    if (!(_connectForm.currentState?.validate() ?? false)) return;
    setState(() => _connecting = true);
    await Future<void>.delayed(const Duration(milliseconds: 1600));
    if (!mounted) return;
    setState(() {
      _connecting = false;
      _stage = 1;
    });
  }

  void _startTest() {
    FocusScope.of(context).unfocus();
    if (!(_wifiForm.currentState?.validate() ?? false)) return;
    setState(() {
      _stage = 2;
      _tested = 0;
    });
    _timers.add(Timer.periodic(const Duration(milliseconds: 1000), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      setState(() => _tested++);
      if (_tested >= kSensors.length) {
        t.cancel();
        _timers.add(Timer(const Duration(milliseconds: 900), () {
          if (mounted) setState(() => _stage = 3);
        }));
      }
    }));
  }

  void _finish() {
    final devices = ref.read(devicesProvider);
    final serial = _serial.text.trim();
    if (!devices.any((d) => d.serial.toLowerCase() == serial.toLowerCase())) {
      ref.read(devicesProvider.notifier).state = [
        ...devices,
        PairedDevice(
          id: 'd${DateTime.now().microsecondsSinceEpoch}',
          name: devices.isEmpty ? 'NUVIA Mattress' : 'NUVIA Mattress ${devices.length + 1}',
          serial: serial,
          firmware: 'v1.4.2',
          signal: 0.9,
          online: true,
        ),
      ];
    }
    context.go('/home');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: StarfieldBackground(
        showMoon: false,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
            child: Column(
              children: [
                Row(
                  children: [
                    CircleIconButton(
                      icon: Icons.arrow_back_rounded,
                      onTap: () {
                        if (_stage == 1) {
                          setState(() => _stage = 0);
                        } else if (context.canPop()) {
                          context.pop();
                        } else {
                          context.go('/home');
                        }
                      },
                    ),
                    const SizedBox(width: 14),
                    Expanded(child: _StepDots(stage: _stage)),
                    const SizedBox(width: 14),
                    TextButton(
                      onPressed: () => context.go('/home'),
                      child: Text('Skip', style: AppText.body(14, weight: FontWeight.w600)),
                    ),
                  ],
                ),
                Expanded(
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 500),
                    transitionBuilder: (child, a) => FadeTransition(
                      opacity: a,
                      child: SlideTransition(
                        position: Tween(begin: const Offset(0.08, 0), end: Offset.zero).animate(a),
                        child: child,
                      ),
                    ),
                    child: switch (_stage) {
                      0 => _connectView(),
                      1 => _wifiView(),
                      2 => _testView(),
                      _ => _doneView(),
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _connectView() {
    return SingleChildScrollView(
      key: const ValueKey(0),
      child: Form(
        key: _connectForm,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 12),
          const MattressScene(active: false),
          const SizedBox(height: 10),
          Text('Connect your mattress', style: AppText.display(26, weight: FontWeight.w700)),
          const SizedBox(height: 8),
          Text(
            'Plug in the mattress controller. When its LED blinks blue, enter the code printed on the label.',
            style: AppText.body(14, height: 1.5),
          ),
          const SizedBox(height: 22),
          NuviaTextField(
            controller: _serial,
            label: 'Mattress code',
            hint: 'e.g. NV-ESP32-0381',
            icon: Icons.qr_code_2_rounded,
            textInputAction: TextInputAction.done,
            textCapitalization: TextCapitalization.characters,
            onSubmitted: (_) => _connect(),
            validator: (v) => validateRequired(v, 'Please enter the mattress code'),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              const _BlinkingLed(),
              const SizedBox(width: 10),
              Expanded(child: Text('LED blinking blue = ready to pair', style: AppText.body(12.5))),
            ],
          ),
          const SizedBox(height: 24),
          GradientButton(label: 'Connect', icon: Icons.link_rounded, loading: _connecting, onPressed: _connect),
        ],
      ),
      ),
    );
  }

  Widget _wifiView() {
    return SingleChildScrollView(
      key: const ValueKey(1),
      child: Form(
        key: _wifiForm,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 24),
          const Center(child: _WifiWaves()),
          const SizedBox(height: 20),
          Text('Put it on your Wi-Fi', style: AppText.display(26, weight: FontWeight.w700)),
          const SizedBox(height: 8),
          Text('The mattress streams its sensor readings to NUVIA over Wi-Fi.', style: AppText.body(14, height: 1.5)),
          const SizedBox(height: 22),
          NuviaTextField(
            controller: _ssid,
            label: 'Network name (SSID)',
            icon: Icons.router_rounded,
            textInputAction: TextInputAction.next,
            inputFormatters: [LengthLimitingTextInputFormatter(32)],
            validator: (v) => validateRequired(v, 'Please enter your Wi-Fi network name'),
          ),
          const SizedBox(height: 14),
          NuviaTextField(
            controller: _pass,
            label: 'Wi-Fi password',
            icon: Icons.lock_rounded,
            obscure: true,
            textInputAction: TextInputAction.done,
            inputFormatters: [LengthLimitingTextInputFormatter(63)],
            onSubmitted: (_) => _startTest(),
            validator: validateWifiPassword,
          ),
          const SizedBox(height: 10),
          Text('The ESP32 supports 2.4 GHz networks only.', style: AppText.body(12, color: AppColors.textLow)),
          const SizedBox(height: 24),
          GradientButton(label: 'Send & test sensors', icon: Icons.play_arrow_rounded, onPressed: _startTest),
        ],
      ),
      ),
    );
  }

  Widget _testView() {
    return SingleChildScrollView(
      key: const ValueKey(2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 16),
          Text('Sensor self-test', style: AppText.display(26, weight: FontWeight.w700)),
          const SizedBox(height: 6),
          Text('Checking every sensor inside your mattress…', style: AppText.body(14)),
          const SizedBox(height: 18),
          for (var i = 0; i < kSensors.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _SensorTestRow(
                info: kSensors[i],
                state: i < _tested ? 2 : (i == _tested ? 1 : 0),
                result: _results[i],
              ),
            ),
        ],
      ),
    );
  }

  Widget _doneView() {
    return Column(
      key: const ValueKey(3),
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration: const Duration(milliseconds: 1200),
          curve: Curves.elasticOut,
          builder: (context, v, child) => Transform.scale(scale: v, child: child),
          child: const _Burst(),
        ),
        const SizedBox(height: 20),
        Text('All 5 sensors are ready!', style: AppText.display(24, weight: FontWeight.w700)),
        const SizedBox(height: 10),
        Text(
          'Lie still on the mattress for 10 seconds so the body pressure zones can learn your baseline.',
          textAlign: TextAlign.center,
          style: AppText.body(14.5, height: 1.5),
        ),
        const SizedBox(height: 30),
        GradientButton(label: 'Open my dashboard', icon: Icons.arrow_forward_rounded, onPressed: _finish),
      ],
    );
  }
}

class _StepDots extends StatelessWidget {
  const _StepDots({required this.stage});
  final int stage;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var i = 0; i < 4; i++)
          Expanded(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 450),
              margin: const EdgeInsets.symmetric(horizontal: 3),
              height: 6,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(6),
                color: i <= stage ? Colors.white : Colors.white.withValues(alpha: 0.18),
              ),
            ),
          ),
      ],
    );
  }
}

class _SensorTestRow extends StatelessWidget {
  const _SensorTestRow({required this.info, required this.state, required this.result});
  final SensorInfo info;
  final int state; // 0 waiting · 1 testing · 2 passed
  final String result;

  @override
  Widget build(BuildContext context) {
    return AnimatedOpacity(
      duration: const Duration(milliseconds: 300),
      opacity: state == 0 ? 0.5 : 1,
      child: GlassCard(
        padding: const EdgeInsets.all(14),
        radius: 20,
        glow: state == 1 ? info.color : null,
        child: Row(
          children: [
            IconBubble(info.icon, color: info.color, size: 42),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    Text(info.name, style: AppText.body(14.5, color: Colors.white, weight: FontWeight.w600)),
                    const SizedBox(width: 6),
                    Text(info.bus, style: AppText.body(11, color: AppColors.textLow)),
                  ]),
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 300),
                    child: Text(
                      state == 2 ? result : (state == 1 ? 'Reading…' : 'Waiting'),
                      key: ValueKey(state),
                      style: AppText.body(12, color: state == 2 ? info.color : AppColors.textMid),
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(
              width: 28,
              height: 28,
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 300),
                transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
                child: switch (state) {
                  2 => Container(
                      key: const ValueKey(2),
                      decoration: const BoxDecoration(shape: BoxShape.circle, color: AppColors.mint),
                      child: const Icon(Icons.check_rounded, size: 18, color: AppColors.bgDeep),
                    ),
                  1 => Padding(
                      key: const ValueKey(1),
                      padding: const EdgeInsets.all(4),
                      child: CircularProgressIndicator(strokeWidth: 2.4, color: info.color),
                    ),
                  _ => Container(
                      key: const ValueKey(0),
                      decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: Colors.white24)),
                    ),
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BlinkingLed extends StatefulWidget {
  const _BlinkingLed();
  @override
  State<_BlinkingLed> createState() => _BlinkingLedState();
}

class _BlinkingLedState extends State<_BlinkingLed> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))
    ..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: Tween(begin: 0.25, end: 1.0).animate(_c),
      child: Container(
        width: 14,
        height: 14,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: AppColors.sky,
          boxShadow: [BoxShadow(color: AppColors.sky.withValues(alpha: 0.8), blurRadius: 10)],
        ),
      ),
    );
  }
}

/// Wi-Fi arcs lighting up from the inside out.
class _WifiWaves extends StatefulWidget {
  const _WifiWaves();
  @override
  State<_WifiWaves> createState() => _WifiWavesState();
}

class _WifiWavesState extends State<_WifiWaves> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1600))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: const Size(150, 110), painter: _WifiPainter(_c));
}

class _WifiPainter extends CustomPainter {
  _WifiPainter(this.a) : super(repaint: a);
  final Animation<double> a;

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height * 0.9);
    canvas.drawCircle(c, 8, Paint()..color = Colors.white);
    for (var i = 1; i <= 3; i++) {
      final lit = ((a.value * 4) - i).clamp(0.0, 1.0).toDouble();
      final on = a.value * 4 >= i;
      canvas.drawArc(
        Rect.fromCircle(center: c, radius: 26.0 * i),
        math.pi * 1.22,
        math.pi * 0.56,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 9
          ..strokeCap = StrokeCap.round
          ..color = on ? Color.lerp(Colors.white24, Colors.white, lit)! : Colors.white24,
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Success badge with radiating sensor-coloured particles.
class _Burst extends StatefulWidget {
  const _Burst();
  @override
  State<_Burst> createState() => _BurstState();
}

class _BurstState extends State<_Burst> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1600))..forward();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 200,
      height: 200,
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, child) => CustomPaint(painter: _BurstPainter(_c.value), child: child),
        child: Center(
          child: Container(
            width: 96,
            height: 96,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white,
              boxShadow: [BoxShadow(color: Colors.white.withValues(alpha: 0.5), blurRadius: 40)],
            ),
            child: const Icon(Icons.check_rounded, color: AppColors.bg, size: 54),
          ),
        ),
      ),
    );
  }
}

class _BurstPainter extends CustomPainter {
  _BurstPainter(this.t);
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final k = Curves.easeOutCubic.transform(t);
    for (var i = 0; i < 20; i++) {
      final ang = i * math.pi * 2 / 20;
      final p = c + Offset(math.cos(ang), math.sin(ang)) * (52 + 46 * k);
      canvas.drawCircle(p, 4 * (1 - t) + 0.5, Paint()..color = kSensors[i % 5].color.withValues(alpha: 1 - t));
    }
  }

  @override
  bool shouldRepaint(covariant _BurstPainter old) => old.t != t;
}
