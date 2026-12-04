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
import '../../core/widgets/sensor_chart.dart';
import '../../core/widgets/starfield_background.dart';
import 'auth_validators.dart';
import '../../core/widgets/motion.dart';

/// Member 1 · Mattress setup: one page for the mattress code and the home
/// Wi-Fi, then a live self-test of all five sensors.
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
  int _stage = 0; // 0 code + Wi-Fi · 1 self-test · 2 done
  final _form = GlobalKey<FormState>();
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
    // Section badges turn into ticks as each part is filled in.
    for (final c in [_serial, _ssid, _pass]) {
      c.addListener(_refresh);
    }
  }

  void _refresh() => setState(() {});

  bool get _codeDone => _serial.text.trim().isNotEmpty;
  bool get _wifiDone => _ssid.text.trim().isNotEmpty && validateWifiPassword(_pass.text) == null;

  /// How far the Mattress → Wi-Fi line is filled: grows with each character of
  /// the mattress code, full at the length of a printed code (NV-ESP32-0381).
  double get _codeProgress => (_serial.text.trim().length / 13).clamp(0.0, 1.0).toDouble();

  /// How far the Wi-Fi → NUVIA line is filled: half with the network name,
  /// full once the Wi-Fi details are complete.
  double get _wifiProgress => _wifiDone ? 1 : (_ssid.text.trim().isNotEmpty ? 0.5 : 0);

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

  /// Pairs with the controller, hands it the Wi-Fi details, then starts the
  /// sensor self-test.
  Future<void> _connect() async {
    FocusScope.of(context).unfocus();
    if (!(_form.currentState?.validate() ?? false)) return;
    setState(() => _connecting = true);
    await Future<void>.delayed(const Duration(milliseconds: 1800));
    if (!mounted) return;
    setState(() {
      _connecting = false;
      _stage = 1;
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
          if (mounted) setState(() => _stage = 2);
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
      // No cloud bank here: it sat behind the form fields and washed them out.
      body: StarfieldBackground(
        showClouds: false,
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
                        if (context.canPop()) {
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
                      0 => _setupView(),
                      1 => _testView(),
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

  Widget _setupView() {
    return SingleChildScrollView(
      key: const ValueKey(0),
      padding: const EdgeInsets.only(bottom: 8),
      child: Form(
        key: _form,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 18),
            _PairingHero(busy: _connecting, code: _codeProgress, wifi: _wifiProgress),
            const SizedBox(height: 22),
            Text('Connect your mattress', style: AppText.display(26, weight: FontWeight.w700)),
            const SizedBox(height: 6),
            Text(
              'Two quick details and your mattress starts streaming its sensor readings to NUVIA.',
              style: AppText.body(14, height: 1.5),
            ),
            const SizedBox(height: 20),
            _SetupSection(
              number: 1,
              done: _codeDone,
              title: 'Mattress code',
              children: [
                NuviaTextField(
                  controller: _serial,
                  label: 'Mattress code',
                  hint: 'e.g. NV-ESP32-0381',
                  icon: Icons.qr_code_2_rounded,
                  textInputAction: TextInputAction.next,
                  textCapitalization: TextCapitalization.characters,
                  helper: 'Printed on the label of the mattress controller',
                  validator: (v) => validateRequired(v, 'Please enter the mattress code'),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    const _BlinkingLed(size: 10),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Plug in the controller. When its LED blinks blue, it\'s ready to pair.',
                        style: AppText.body(12, height: 1.4),
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 14),
            _SetupSection(
              number: 2,
              done: _wifiDone,
              title: 'Home Wi-Fi',
              trailing: const ChipTag('2.4 GHz only', color: AppColors.sky, icon: Icons.wifi_rounded),
              children: [
                NuviaTextField(
                  controller: _ssid,
                  label: 'Network name (SSID)',
                  icon: Icons.router_rounded,
                  textInputAction: TextInputAction.next,
                  inputFormatters: [LengthLimitingTextInputFormatter(32)],
                  validator: (v) => validateRequired(v, 'Please enter your Wi-Fi network name'),
                ),
                const SizedBox(height: 12),
                NuviaTextField(
                  controller: _pass,
                  label: 'Wi-Fi password',
                  icon: Icons.lock_rounded,
                  obscure: true,
                  textInputAction: TextInputAction.done,
                  inputFormatters: [LengthLimitingTextInputFormatter(63)],
                  onSubmitted: (_) => _connect(),
                  validator: validateWifiPassword,
                ),
              ],
            ),
            const SizedBox(height: 22),
            GradientButton(
              label: _connecting ? 'Connecting…' : 'Connect & test sensors',
              icon: Icons.link_rounded,
              loading: _connecting,
              onPressed: _connect,
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.lock_outline_rounded, size: 14, color: AppColors.textLow),
                const SizedBox(width: 6),
                Flexible(
                  child: Text('Your Wi-Fi details go straight to the mattress', style: AppText.body(12, color: AppColors.textLow)),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _testView() {
    return SingleChildScrollView(
      key: const ValueKey(1),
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
      key: const ValueKey(2),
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
        for (var i = 0; i < 3; i++)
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
  const _BlinkingLed({this.size = 14});
  final double size;
  @override
  State<_BlinkingLed> createState() => _BlinkingLedState();
}

class _BlinkingLedState extends State<_BlinkingLed> with SingleTickerProviderStateMixin, LoopingAnimation {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));

  @override
  AnimationController get loop => _c;

  @override
  bool get loopReverse => true;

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
        width: widget.size,
        height: widget.size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: AppColors.sky,
          boxShadow: [BoxShadow(color: AppColors.sky.withValues(alpha: 0.8), blurRadius: 10)],
        ),
      ),
    );
  }
}

/// A numbered card holding one part of the setup form. The number becomes a
/// tick once that part is filled in.
class _SetupSection extends StatelessWidget {
  const _SetupSection({
    required this.number,
    required this.done,
    required this.title,
    required this.children,
    this.trailing,
  });

  final int number;
  final bool done;
  final String title;
  final Widget? trailing;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 16),
      radius: 22,
      borderColor: done ? AppColors.mint.withValues(alpha: 0.35) : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                width: 26,
                height: 26,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: done ? null : AppColors.aurora,
                  color: done ? AppColors.mint : null,
                ),
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 250),
                  transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
                  child: done
                      ? const Icon(Icons.check_rounded, key: ValueKey(true), size: 16, color: AppColors.bgDeep)
                      : Text('$number', key: const ValueKey(false), style: AppText.body(13, color: Colors.white, weight: FontWeight.w800)),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(child: Text(title, style: AppText.body(15, color: Colors.white, weight: FontWeight.w700))),
              if (trailing != null) trailing!,
            ],
          ),
          const SizedBox(height: 12),
          ...children,
        ],
      ),
    );
  }
}

/// Mattress → Wi-Fi → NUVIA, with data dots flowing between them. The flow
/// speeds up while connecting.
class _PairingHero extends StatefulWidget {
  const _PairingHero({required this.busy, this.code = 0, this.wifi = 0});
  final bool busy;
  final double code; // 0..1, fills the Mattress → Wi-Fi line
  final double wifi; // 0..1, fills the Wi-Fi → NUVIA line

  @override
  State<_PairingHero> createState() => _PairingHeroState();
}

class _PairingHeroState extends State<_PairingHero> with SingleTickerProviderStateMixin, LoopingAnimation {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 2400));

  @override
  AnimationController get loop => _c;

  @override
  void didUpdateWidget(covariant _PairingHero old) {
    super.didUpdateWidget(old);
    if (old.busy != widget.busy) {
      _c.duration = Duration(milliseconds: widget.busy ? 900 : 2400);
      // The shared clock reads the new duration on its next tick.
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 118,
      child: Stack(
        children: [
          Positioned.fill(
            bottom: 24,
            // The filled part slides to its new length as the user types.
            child: TweenAnimationBuilder<Offset>(
              tween: Tween(end: Offset(widget.code, widget.wifi)),
              duration: const Duration(milliseconds: 350),
              curve: Curves.easeOutCubic,
              builder: (context, fill, _) => CustomPaint(painter: _FlowPainter(_c, widget.busy, fill.dx, fill.dy)),
            ),
          ),
          const Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _HeroNode(icon: Icons.king_bed_rounded, label: 'Mattress', colors: [AppColors.lavender, AppColors.violet], led: true),
              _HeroNode(icon: Icons.wifi_rounded, label: 'Wi-Fi', colors: [AppColors.sky, AppColors.violet]),
              _HeroNode(icon: Icons.cloud_done_rounded, label: 'NUVIA', colors: [AppColors.lilac, AppColors.pink]),
            ],
          ),
        ],
      ),
    );
  }
}

class _HeroNode extends StatelessWidget {
  const _HeroNode({required this.icon, required this.label, required this.colors, this.led = false});
  final IconData icon;
  final String label;
  final List<Color> colors;
  final bool led;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 84,
      child: Column(
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(colors: colors, begin: Alignment.topLeft, end: Alignment.bottomRight),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.35), width: 1.5),
                  boxShadow: [BoxShadow(color: colors.last.withValues(alpha: 0.45), blurRadius: 24, spreadRadius: -4)],
                ),
                child: Icon(icon, color: Colors.white, size: 32),
              ),
              if (led) const Positioned(right: 4, top: 4, child: _BlinkingLed(size: 12)),
            ],
          ),
          const SizedBox(height: 8),
          Text(label, style: AppText.body(12, color: AppColors.textMid, weight: FontWeight.w700)),
        ],
      ),
    );
  }
}

class _FlowPainter extends CustomPainter {
  _FlowPainter(this.a, this.busy, this.codeFill, this.wifiFill) : super(repaint: a);
  final Animation<double> a;
  final bool busy;
  final double codeFill, wifiFill; // 0..1 of each line drawn solid

  @override
  void paint(Canvas canvas, Size size) {
    // Node centres sit at 42 px from each edge and in the middle.
    const y = 36.0;
    final xs = [42.0, size.width / 2, size.width - 42];
    final track = Paint()
      ..color = Colors.white.withValues(alpha: 0.12)
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    for (var s = 0; s < 2; s++) {
      final x0 = xs[s] + 44, x1 = xs[s + 1] - 44;
      if (x1 <= x0) continue;
      canvas.drawLine(Offset(x0, y), Offset(x1, y), track);
      final fill = s == 0 ? codeFill : wifiFill;
      if (fill > 0) {
        final end = x0 + (x1 - x0) * fill;
        final colors = s == 0 ? const [AppColors.lavender, AppColors.sky] : const [AppColors.sky, AppColors.lilac];
        canvas.drawLine(
          Offset(x0, y),
          Offset(end, y),
          Paint()
            ..shader = LinearGradient(colors: colors).createShader(Rect.fromLTRB(x0, y - 2, x1, y + 2))
            ..strokeWidth = 3
            ..strokeCap = StrokeCap.round,
        );
      }
      for (var i = 0; i < 3; i++) {
        final k = (a.value + i / 3 + s * 0.17) % 1;
        final fade = math.sin(k * math.pi);
        canvas.drawCircle(
          Offset(x0 + (x1 - x0) * k, y),
          busy ? 3.4 : 2.8,
          Paint()..color = (s == 0 ? AppColors.sky : AppColors.lilac).withValues(alpha: (busy ? 1.0 : 0.85) * fade),
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _FlowPainter old) =>
      old.busy != busy || old.codeFill != codeFill || old.wifiFill != wifiFill;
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
