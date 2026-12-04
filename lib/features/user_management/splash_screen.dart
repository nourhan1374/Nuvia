import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/providers.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/mattress_scene.dart';
import '../../core/widgets/starfield_background.dart';

class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1300))
    ..forward();
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer(const Duration(milliseconds: 1600), _continue);
  }

  /// Onboarding only the first time; after that straight to login.
  void _continue() {
    _timer?.cancel();
    if (!mounted) return;
    final seen = ref.read(prefsProvider).getBool(kOnboardingSeenKey) ?? false;
    context.go(seen ? '/login' : '/onboarding');
  }

  @override
  void dispose() {
    _timer?.cancel();
    _c.dispose();
    super.dispose();
  }

  double _i(double a, double b, Curve curve) => curve.transform(Interval(a, b).transform(_c.value));

  @override
  Widget build(BuildContext context) {
    const word = 'NUVIA';
    return Scaffold(
      // Tap anywhere to skip the intro.
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _continue,
        child: StarfieldBackground(
        starCount: 120,
        cloudHeight: 0.3,
        child: SafeArea(
          child: AnimatedBuilder(
            animation: _c,
            builder: (context, _) {
              final scene = _i(0, 0.5, Curves.easeOutBack);
              return Column(
                children: [
                  const Spacer(flex: 3),
                  // Letters rise one by one
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (var i = 0; i < word.length; i++)
                        Builder(builder: (context) {
                          final t = _i(0.3 + i * 0.08, 0.6 + i * 0.08, Curves.easeOutBack);
                          return Opacity(
                            opacity: t.clamp(0.0, 1.0).toDouble(),
                            child: Transform.translate(
                              offset: Offset(0, 30 * (1 - t)),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 4),
                                child: Text(word[i], style: AppText.display(52, weight: FontWeight.w700)),
                              ),
                            ),
                          );
                        }),
                    ],
                  ),
                  Opacity(
                    opacity: _i(0.7, 1, Curves.easeOut),
                    child: Text('Smart mattress · sleep tracker', style: AppText.body(15, color: AppColors.textMid)),
                  ),
                  const Spacer(),
                  Opacity(
                    opacity: scene.clamp(0.0, 1.0).toDouble(),
                    child: Transform.translate(
                      offset: Offset(0, 60 * (1 - scene)),
                      child: const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 28),
                        child: MattressScene(breathsPerMin: 12, heartRate: 60),
                      ),
                    ),
                  ),
                  const Spacer(flex: 2),
                ],
              );
            },
          ),
        ),
      ),
      ),
    );
  }
}
