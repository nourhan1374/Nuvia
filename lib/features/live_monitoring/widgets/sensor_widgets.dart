import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/motion.dart';

/// Semicircular gauge with a gradient arc and an animated needle.
class ArcGauge extends StatelessWidget {
  const ArcGauge({
    super.key,
    required this.value,
    required this.min,
    required this.max,
    required this.label,
    required this.unit,
    required this.colors,
    this.decimals = 1,
    this.size = 150,
  });

  final double value, min, max;
  final String label, unit;
  final List<Color> colors;
  final int decimals;
  final double size;

  @override
  Widget build(BuildContext context) {
    final f = ((value - min) / (max - min)).clamp(0.0, 1.0).toDouble();
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: f),
      duration: const Duration(milliseconds: 900),
      curve: Curves.easeOutBack,
      builder: (context, v, _) => SizedBox(
        width: size,
        height: size * 0.68,
        child: CustomPaint(
          painter: _ArcPainter(v, colors),
          child: Align(
            alignment: const Alignment(0, 0.75),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('${(min + (max - min) * v).toStringAsFixed(decimals)}$unit', style: AppText.display(size * 0.15)),
                Text(label, style: AppText.body(11, color: AppColors.textMid)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ArcPainter extends CustomPainter {
  _ArcPainter(this.v, this.colors);
  final double v;
  final List<Color> colors;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.width * 0.075;
    final c = Offset(size.width / 2, size.height * 0.92);
    final r = size.width / 2 - stroke;
    final rect = Rect.fromCircle(center: c, radius: r);
    canvas.drawArc(rect, math.pi, math.pi, false, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..color = Colors.white.withValues(alpha: 0.10));
    canvas.drawArc(rect, math.pi, math.pi * v.clamp(0.0, 1.0), false, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..shader = SweepGradient(
        startAngle: math.pi,
        endAngle: math.pi * 2,
        colors: colors,
      ).createShader(rect));
    final a = math.pi + math.pi * v.clamp(0.0, 1.0);
    final tip = c + Offset(math.cos(a), math.sin(a)) * r;
    canvas.drawCircle(tip, stroke * 0.75, Paint()..color = Colors.white);
    canvas.drawCircle(tip, stroke * 0.4, Paint()..color = colors.last);
  }

  @override
  bool shouldRepaint(covariant _ArcPainter old) => old.v != v;
}

/// Circle that fills with gently animated water — used for humidity.
class WaterFill extends StatefulWidget {
  const WaterFill({super.key, required this.percent, this.size = 130, this.color = AppColors.sht});
  final double percent; // 0..100
  final double size;
  final Color color;

  @override
  State<WaterFill> createState() => _WaterFillState();
}

class _WaterFillState extends State<WaterFill> with SingleTickerProviderStateMixin, LoopingAnimation {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 3));

  @override
  AnimationController get loop => _c;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: widget.percent / 100),
      duration: const Duration(milliseconds: 1000),
      curve: Curves.easeOutCubic,
      builder: (context, level, _) => SizedBox.square(
        dimension: widget.size,
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) => CustomPaint(
            painter: _WaterPainter(level, _c.value, widget.color),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('${(level * 100).round()}%', style: AppText.display(widget.size * 0.2)),
                  Text('RH', style: AppText.body(11, color: Colors.white70, weight: FontWeight.w600)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _WaterPainter extends CustomPainter {
  _WaterPainter(this.level, this.t, this.color);
  final double level, t;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2;
    final circle = Path()..addOval(Rect.fromCircle(center: c, radius: r - 3));
    canvas.drawCircle(c, r - 3, Paint()..color = Colors.white.withValues(alpha: 0.07));
    canvas.save();
    canvas.clipPath(circle);
    for (var layer = 0; layer < 2; layer++) {
      final y0 = size.height * (1 - level);
      final path = Path()..moveTo(0, size.height);
      for (double x = 0; x <= size.width; x += 3) {
        final y = y0 + math.sin((x / size.width * 2 + t * (layer == 0 ? 1 : -1)) * math.pi * 2 + layer) * 5;
        path.lineTo(x, y);
      }
      path
        ..lineTo(size.width, size.height)
        ..close();
      canvas.drawPath(
        path,
        Paint()
          ..shader = LinearGradient(
            colors: [color.withValues(alpha: layer == 0 ? 0.9 : 0.5), AppColors.violet.withValues(alpha: layer == 0 ? 0.9 : 0.5)],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ).createShader(Offset.zero & size),
      );
    }
    canvas.restore();
    canvas.drawCircle(c, r - 2, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..color = color.withValues(alpha: 0.7));
  }

  @override
  bool shouldRepaint(covariant _WaterPainter old) => true;
}

/// Bouncing equalizer bars — active while the microphone hears snoring.
class Equalizer extends StatefulWidget {
  const Equalizer({super.key, required this.active, required this.color, this.bars = 5, this.height = 34});
  final bool active;
  final Color color;
  final int bars;
  final double height;

  @override
  State<Equalizer> createState() => _EqualizerState();
}

class _EqualizerState extends State<Equalizer> with SingleTickerProviderStateMixin, LoopingAnimation {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));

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
      width: widget.bars * 7.0,
      height: widget.height,
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) => Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (var i = 0; i < widget.bars; i++)
              Container(
                width: 4,
                height: widget.active
                    ? 6 + (widget.height - 6) * (0.5 + 0.5 * math.sin(_c.value * math.pi * 2 * (i.isEven ? 2 : 3) + i * 1.3))
                    : 5.0 + (i % 2) * 3,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(3),
                  color: widget.color.withValues(alpha: widget.active ? 1 : 0.4),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Left ↔ right load balance from the FSR zones.
class BalanceBar extends StatelessWidget {
  const BalanceBar({super.key, required this.balance});
  final double balance; // -1 left … +1 right

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        LayoutBuilder(builder: (context, c) {
          final w = c.maxWidth;
          return SizedBox(
            height: 26,
            child: Stack(
              alignment: Alignment.centerLeft,
              children: [
                Container(
                  height: 10,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    gradient: LinearGradient(colors: [
                      AppColors.fsr.withValues(alpha: 0.4),
                      Colors.white.withValues(alpha: 0.12),
                      AppColors.fsr.withValues(alpha: 0.4),
                    ]),
                  ),
                ),
                Positioned(left: w / 2 - 1, child: Container(width: 2, height: 18, color: Colors.white38)),
                AnimatedPositioned(
                  duration: const Duration(milliseconds: 700),
                  curve: Curves.easeOutBack,
                  left: (w - 26) * (balance.clamp(-1.0, 1.0) + 1) / 2,
                  child: Container(
                    width: 26,
                    height: 26,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white,
                      border: Border.all(color: AppColors.fsr, width: 4),
                      boxShadow: [BoxShadow(color: AppColors.fsr.withValues(alpha: 0.6), blurRadius: 10)],
                    ),
                  ),
                ),
              ],
            ),
          );
        }),
        const SizedBox(height: 6),
        Row(
          children: [
            Text('Left', style: AppText.body(11, color: AppColors.textMid)),
            const Spacer(),
            Text(
              balance.abs() < 0.08 ? 'Centered' : '${(balance.abs() * 100).round()}% ${balance < 0 ? 'left' : 'right'}',
              style: AppText.body(11.5, color: Colors.white, weight: FontWeight.w600),
            ),
            const Spacer(),
            Text('Right', style: AppText.body(11, color: AppColors.textMid)),
          ],
        ),
      ],
    );
  }
}

/// Number with a big value and a small unit, animating between values.
class BigReading extends StatelessWidget {
  const BigReading({super.key, required this.value, required this.unit, this.decimals = 0, this.size = 30, this.color = Colors.white});
  final double value;
  final String unit;
  final int decimals;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        TweenAnimationBuilder<double>(
          tween: Tween(begin: value, end: value),
          duration: const Duration(milliseconds: 600),
          builder: (context, v, _) => Text(v.toStringAsFixed(decimals), style: AppText.display(size, color: color)),
        ),
        const SizedBox(width: 4),
        Text(unit, style: AppText.body(size * 0.4, color: AppColors.textMid, weight: FontWeight.w500)),
      ],
    );
  }
}

/// Shown on Home and Live when the mattress can't be reached.
class ConnectionErrorView extends StatelessWidget {
  const ConnectionErrorView({super.key, required this.onRetry});
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const IconBubble(Icons.wifi_off_rounded, color: AppColors.coral, size: 72),
            const SizedBox(height: 18),
            Text('Can\'t reach your mattress', textAlign: TextAlign.center, style: AppText.display(20)),
            const SizedBox(height: 8),
            Text('Check that the ESP32 is powered and on Wi-Fi.', textAlign: TextAlign.center, style: AppText.body(14)),
            const SizedBox(height: 22),
            GradientButton(label: 'Try again', expand: false, onPressed: onRetry),
          ],
        ),
      ),
    );
  }
}
