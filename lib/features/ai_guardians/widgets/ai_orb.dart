import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/motion.dart';

/// A living "thinking" orb: three aurora blobs swirling inside a sphere.
class AiOrb extends StatefulWidget {
  const AiOrb({super.key, this.size = 88});
  final double size;

  @override
  State<AiOrb> createState() => _AiOrbState();
}

class _AiOrbState extends State<AiOrb> with SingleTickerProviderStateMixin, LoopingAnimation {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 8));

  @override
  AnimationController get loop => _c;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: widget.size,
      child: RepaintBoundary(
        child: CustomPaint(
          painter: _AiOrbPainter(_c),
          child: Center(child: Icon(Icons.auto_awesome_rounded, color: Colors.white, size: widget.size * 0.3)),
        ),
      ),
    );
  }
}

class _AiOrbPainter extends CustomPainter {
  _AiOrbPainter(this.a) : super(repaint: a);
  final Animation<double> a;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2;
    final t = a.value * math.pi * 2;

    canvas.drawCircle(
      c,
      r,
      Paint()
        ..color = AppColors.violet.withValues(alpha: 0.5)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 16),
    );

    canvas.save();
    canvas.clipPath(Path()..addOval(Rect.fromCircle(center: c, radius: r * 0.86)));
    canvas.drawCircle(c, r, Paint()..color = const Color(0xFF1B1550));

    void blob(Color color, double phase, double k) {
      final p = c + Offset(math.cos(t * k + phase), math.sin(t * (k + 1) + phase)) * r * 0.35;
      canvas.drawCircle(
        p,
        r * 0.75,
        Paint()
          ..blendMode = BlendMode.plus
          ..shader = RadialGradient(colors: [color.withValues(alpha: 0.85), color.withValues(alpha: 0)])
              .createShader(Rect.fromCircle(center: p, radius: r * 0.75)),
      );
    }

    blob(AppColors.violet, 0, 1);
    blob(AppColors.teal, 2.1, 2);
    blob(AppColors.coral, 4.2, 1);
    canvas.restore();

    canvas.drawCircle(
      c,
      r * 0.86,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..shader = SweepGradient(
          colors: const [AppColors.teal, AppColors.lavender, AppColors.coral, AppColors.teal],
          transform: GradientRotation(t),
        ).createShader(Rect.fromCircle(center: c, radius: r)),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Types text out character by character with a blinking cursor.
class TypewriterText extends StatefulWidget {
  const TypewriterText(this.text, {super.key, this.style, this.charDelay = const Duration(milliseconds: 22)});
  final String text;
  final TextStyle? style;
  final Duration charDelay;

  @override
  State<TypewriterText> createState() => _TypewriterTextState();
}

class _TypewriterTextState extends State<TypewriterText> {
  int _shown = 0;
  Timer? _timer;
  bool _cursor = true;
  Timer? _blink;

  @override
  void initState() {
    super.initState();
    // Two letters per tick at half the rate: the same typing speed with half
    // the redraws (on the web each redraw repaints the whole screen).
    _timer = Timer.periodic(widget.charDelay * 2, (t) {
      if (!mounted) return;
      setState(() => _shown += 2);
      if (_shown >= widget.text.length) {
        t.cancel();
        _blink?.cancel(); // finished: the cursor goes away instead of blinking forever
      }
    });
    _blink = Timer.periodic(const Duration(milliseconds: 500), (_) {
      if (mounted) setState(() => _cursor = !_cursor);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _blink?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final style = widget.style ?? AppText.body(14, color: AppColors.textHi, height: 1.5);
    final done = _shown >= widget.text.length;
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(text: widget.text.substring(0, _shown.clamp(0, widget.text.length))),
          if (!done)
            TextSpan(text: '▍', style: style.copyWith(color: AppColors.teal.withValues(alpha: _cursor ? 1 : 0.4))),
        ],
      ),
      style: style,
    );
  }
}
