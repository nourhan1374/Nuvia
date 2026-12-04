import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/providers.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/mattress_scene.dart';
import '../../core/widgets/sensor_chart.dart';
import '../../core/widgets/motion.dart';
import '../../core/widgets/starfield_background.dart';

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final _pc = PageController();
  int _page = 0;

  static const _pages = [
    ('Your mattress,\nquietly sensing', 'Five sensors live inside the NUVIA mattress. Nothing to wear, nothing to charge — just lie down.'),
    ('Every sensor,\ncharted live', 'Heart rate, body pressure, snoring & coughing, humidity & room temperature and asthma detection — streamed every second.'),
    ('AI that watches\nover your night', 'Personal insights and Guardians that flag patterns unusual for you, with the sensor evidence behind them.'),
  ];

  @override
  void dispose() {
    _pc.dispose();
    super.dispose();
  }

  /// Leaves onboarding for good: it won't show again on this device.
  void _finish() {
    ref.read(prefsProvider).setBool(kOnboardingSeenKey, true);
    context.go('/login');
  }

  void _next() {
    if (_page == _pages.length - 1) {
      _finish();
    } else {
      _pc.nextPage(duration: const Duration(milliseconds: 600), curve: Curves.easeInOutCubic);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: StarfieldBackground(
        child: SafeArea(
          child: Column(
            children: [
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: _finish,
                  child: Text('Skip', style: AppText.body(14, color: AppColors.textMid, weight: FontWeight.w700)),
                ),
              ),
              Expanded(
                child: PageView.builder(
                  controller: _pc,
                  itemCount: _pages.length,
                  onPageChanged: (i) => setState(() => _page = i),
                  itemBuilder: (context, i) => AnimatedBuilder(
                    animation: _pc,
                    builder: (context, _) {
                      final page = _pc.hasClients && _pc.position.haveDimensions ? (_pc.page ?? 0) : 0.0;
                      final delta = (page - i).clamp(-1.0, 1.0).toDouble();
                      return Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 28),
                        child: Column(
                          children: [
                            Expanded(
                              child: Transform.translate(
                                offset: Offset(delta * 140, 0),
                                child: Opacity(
                                  opacity: (1 - delta.abs()).clamp(0.0, 1.0).toDouble(),
                                  child: Center(child: FittedBox(child: _illustration(i))),
                                ),
                              ),
                            ),
                            Transform.translate(
                              offset: Offset(delta * 60, 0),
                              child: Column(
                                children: [
                                  Text(
                                    _pages[i].$1,
                                    textAlign: TextAlign.center,
                                    style: AppText.display(30, height: 1.15),
                                  ),
                                  const SizedBox(height: 14),
                                  Text(
                                    _pages[i].$2,
                                    textAlign: TextAlign.center,
                                    style: AppText.body(15, height: 1.5),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 24),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < _pages.length; i++)
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 400),
                      curve: Curves.easeOutCubic,
                      margin: const EdgeInsets.symmetric(horizontal: 4),
                      width: i == _page ? 30 : 8,
                      height: 8,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(8),
                        gradient: i == _page ? AppColors.aurora : null,
                        color: i == _page ? null : Colors.white.withValues(alpha: 0.18),
                      ),
                    ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(28, 28, 28, 20),
                child: GradientButton(
                  label: _page == _pages.length - 1 ? 'Get started' : 'Next',
                  icon: _page == _pages.length - 1 ? Icons.arrow_forward_rounded : null,
                  onPressed: _next,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _illustration(int i) => switch (i) {
        0 => const SizedBox(width: 320, child: MattressScene(breathsPerMin: 13, heartRate: 60)),
        1 => const _SensorOrbit(),
        _ => const _GuardianShield(),
      };
}

/// Five sensor bubbles orbiting a live mini chart.
class _SensorOrbit extends StatefulWidget {
  const _SensorOrbit();
  @override
  State<_SensorOrbit> createState() => _SensorOrbitState();
}

class _SensorOrbitState extends State<_SensorOrbit> with SingleTickerProviderStateMixin, LoopingAnimation {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 16));

  @override
  AnimationController get loop => _c;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 300,
      height: 300,
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) {
          final t = _c.value * math.pi * 2;
          return Stack(
            alignment: Alignment.center,
            children: [
              Container(
                width: 236,
                height: 236,
                decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: Colors.white.withValues(alpha: 0.15), width: 1.5)),
              ),
              // centre: animated mini bar chart
              Container(
                width: 120,
                height: 120,
                padding: const EdgeInsets.fromLTRB(18, 28, 18, 28),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: 0.12),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.25)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    for (var i = 0; i < 5; i++)
                      Container(
                        width: 10,
                        height: 14 + 44 * (0.5 + 0.5 * math.sin(t * 4 + i * 1.2)),
                        decoration: BoxDecoration(color: kSensors[i].color, borderRadius: BorderRadius.circular(5)),
                      ),
                  ],
                ),
              ),
              for (var i = 0; i < kSensors.length; i++)
                Builder(builder: (context) {
                  final ang = t + i * math.pi * 2 / kSensors.length;
                  return Transform.translate(
                    offset: Offset(math.cos(ang) * 118, math.sin(ang) * 118),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconBubble(kSensors[i].icon, color: kSensors[i].color, size: 46),
                        const SizedBox(height: 2),
                        Text(kSensors[i].name, style: AppText.body(11, color: Colors.white, weight: FontWeight.w600)),
                      ],
                    ),
                  );
                }),
            ],
          );
        },
      ),
    );
  }
}

class _GuardianShield extends StatelessWidget {
  const _GuardianShield();

  // The shield badge stays still; only the rings around it ripple outward.
  @override
  Widget build(BuildContext context) {
    return RippleRings(
      size: 280,
      color: Colors.white,
      count: 4,
      child: Container(
        width: 120,
        height: 120,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: AppColors.dream,
          boxShadow: [BoxShadow(color: AppColors.lilac.withValues(alpha: 0.6), blurRadius: 40)],
        ),
        child: const Icon(Icons.shield_rounded, color: Colors.white, size: 56),
      ),
    );
  }
}
