import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/motion.dart';
import 'mode_content.dart';

/// Slowly moving icons behind a mode's header. Every mode has its own motion:
/// bubbles rising (parent), a heartbeat (athlete), planes drifting (travel),
/// orbiting hearts (couple), gentle breathing (elderly) and so on.
/// Everything is slow and low-opacity so it stays easy on the eyes.
class ModeMotif extends StatefulWidget {
  const ModeMotif({super.key, required this.style, required this.icons});
  final MotifStyle style;
  final List<IconData> icons;

  @override
  State<ModeMotif> createState() => _ModeMotifState();
}

class _ModeMotifState extends State<ModeMotif> with SingleTickerProviderStateMixin, LoopingAnimation {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(seconds: 16));

  @override
  AnimationController get loop => _c;

  static const _spots = [
    Alignment(-0.82, -0.55),
    Alignment(0.82, -0.62),
    Alignment(-0.62, 0.55),
    Alignment(0.72, 0.5),
    Alignment(0.0, -0.88),
    Alignment(-0.95, 0.05),
    Alignment(0.95, 0.02),
  ];

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final icons = widget.icons;
    final n = icons.length;
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) {
          final t = _c.value;
          return Stack(
            fit: StackFit.expand,
            children: [
              for (var i = 0; i < n; i++) _one(i, n, t, icons[i]),
            ],
          );
        },
      ),
    );
  }

  Widget _one(int i, int n, double t, IconData icon) {
    final p = (t + i / n) % 1.0;
    final spot = _spots[i % _spots.length];
    Alignment a = spot;
    double opacity = 0.4;
    double scale = 1;

    switch (widget.style) {
      case MotifStyle.rise:
        a = Alignment(-0.85 + 1.7 * ((i * 0.37) % 1.0) + 0.06 * math.sin(2 * math.pi * p * 2), 1.1 - 2.2 * p);
        opacity = 0.55 * math.sin(math.pi * p);
        scale = 0.8 + 0.5 * (1 - p);
      case MotifStyle.orbit:
        final ang = 2 * math.pi * p;
        a = Alignment(0.82 * math.cos(ang), 0.5 * math.sin(ang) - 0.1);
        opacity = 0.42;
        scale = 0.9 + 0.25 * math.sin(ang);
      case MotifStyle.pulse:
        final beat = 0.5 + 0.5 * math.sin(2 * math.pi * 3 * t + i);
        scale = 1 + 0.16 * beat;
        opacity = 0.3 + 0.25 * beat;
      case MotifStyle.drift:
        a = Alignment(-1.2 + 2.4 * p, -0.75 + 0.3 * (i % 4));
        opacity = 0.5 * math.sin(math.pi * p);
      case MotifStyle.twinkle:
        opacity = 0.12 + 0.38 * (0.5 + 0.5 * math.sin(2 * math.pi * (p * 2)));
        scale = 0.9 + 0.2 * opacity;
      case MotifStyle.breathe:
        final b = 0.5 + 0.5 * math.sin(2 * math.pi * t);
        scale = 0.9 + 0.3 * b;
        opacity = 0.22 + 0.2 * b;
    }

    return Align(
      alignment: a,
      child: Opacity(
        opacity: opacity.clamp(0.0, 1.0),
        child: Transform.scale(
          scale: scale,
          child: Icon(icon, color: Colors.white, size: 22.0 + (i % 3) * 7),
        ),
      ),
    );
  }
}
