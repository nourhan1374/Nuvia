import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';

/// One shared clock for every endless decorative animation (sky, mattress,
/// pulsing dots, orbs...). It ticks [fps] times a second while anything is
/// listening, and stops when nothing is.
///
/// Why: on the web every frame redraws the whole screen. With each decoration
/// on its own full-speed ticker the app asked for a frame on every screen
/// refresh, even when idle. Sharing one 20 fps clock keeps the movement and
/// caps decorative redraws at 20 a second, however many are on screen.
class AmbientClock {
  AmbientClock._();
  static final instance = AmbientClock._();

  static const fps = 20;

  final _listeners = <VoidCallback>{};
  final _watch = Stopwatch();
  Timer? _timer;

  /// Seconds of animation so far. Pauses while nothing is listening, so
  /// animations carry on where they stopped.
  double get seconds => _watch.elapsedMicroseconds / 1e6;

  void subscribe(VoidCallback listener) {
    if (!_listeners.add(listener) || _timer != null) return;
    _watch.start();
    _timer = Timer.periodic(const Duration(microseconds: 1000000 ~/ fps), (_) {
      for (final l in List.of(_listeners)) {
        l();
      }
    });
  }

  void unsubscribe(VoidCallback listener) {
    if (!_listeners.remove(listener) || _listeners.isNotEmpty) return;
    _timer?.cancel();
    _timer = null;
    _watch.stop();
  }
}

/// Whether endless decorations here should move: not while the phone's
/// "reduce motion" setting is on, and not while the screen is hidden (another
/// tab, or behind another page). Call from didChangeDependencies.
bool ambientMotionAllowed(BuildContext context) =>
    TickerMode.valuesOf(context).enabled && !(MediaQuery.maybeDisableAnimationsOf(context) ?? false);

/// For widgets with an endless decorative animation: [loop] follows the shared
/// [AmbientClock] (its duration is one cycle), and stands still while
/// [ambientMotionAllowed] is false.
mixin LoopingAnimation<T extends StatefulWidget> on State<T> {
  AnimationController get loop;

  /// Play forwards and backwards (e.g. a blinking light).
  bool get loopReverse => false;

  bool _looping = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _setLooping(ambientMotionAllowed(context));
  }

  void _setLooping(bool on) {
    if (on == _looping) return;
    _looping = on;
    on ? AmbientClock.instance.subscribe(_onClock) : AmbientClock.instance.unsubscribe(_onClock);
  }

  void _onClock() {
    final cycle = (loop.duration ?? const Duration(seconds: 1)).inMicroseconds / 1e6;
    final t = (AmbientClock.instance.seconds % cycle) / cycle;
    loop.value = loopReverse ? 1 - (2 * t - 1).abs() : t;
  }

  @override
  void dispose() {
    _setLooping(false);
    super.dispose();
  }
}

/// Fades and slides a child in after [delay]. Use with increasing delays for
/// staggered entrances.
class FadeSlideIn extends StatefulWidget {
  const FadeSlideIn({
    super.key,
    required this.child,
    this.delay = Duration.zero,
    this.offset = const Offset(0, 0.08),
    this.duration = const Duration(milliseconds: 650),
  });

  final Widget child;
  final Duration delay;
  final Offset offset;
  final Duration duration;

  @override
  State<FadeSlideIn> createState() => _FadeSlideInState();
}

class _FadeSlideInState extends State<FadeSlideIn> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: widget.duration);
  late final Animation<double> _fade = CurvedAnimation(parent: _c, curve: Curves.easeOut);
  late final Animation<Offset> _slide =
      Tween(begin: widget.offset, end: Offset.zero).animate(CurvedAnimation(parent: _c, curve: Curves.easeOutCubic));
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    if (widget.delay == Duration.zero) {
      _c.forward();
    } else {
      _timer = Timer(widget.delay, () {
        if (mounted) _c.forward();
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // "Reduce motion" (the phone's or NUVIA's own, see Settings → Preferences):
    // show the content straight away.
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) return widget.child;
    return FadeTransition(opacity: _fade, child: SlideTransition(position: _slide, child: widget.child));
  }
}

Duration stagger(int i, {int base = 60, int step = 70}) => Duration(milliseconds: base + step * i);

/// Counts smoothly to [value] whenever it changes.
class AnimatedNumber extends StatelessWidget {
  const AnimatedNumber({
    super.key,
    required this.value,
    this.decimals = 0,
    this.style,
    this.suffix = '',
    this.duration = const Duration(milliseconds: 900),
  });

  final double value;
  final int decimals;
  final TextStyle? style;
  final String suffix;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: value),
      duration: duration,
      curve: Curves.easeOutCubic,
      builder: (context, v, _) => Text('${v.toStringAsFixed(decimals)}$suffix', style: style),
    );
  }
}

/// A small status dot with an expanding halo.
class PulsingDot extends StatefulWidget {
  const PulsingDot({super.key, this.color = AppColors.mint, this.size = 8});
  final Color color;
  final double size;

  @override
  State<PulsingDot> createState() => _PulsingDotState();
}

class _PulsingDotState extends State<PulsingDot> with SingleTickerProviderStateMixin, LoopingAnimation {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1600));

  @override
  AnimationController get loop => _c;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.size;
    return SizedBox(
      width: s * 3,
      height: s * 3,
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) {
          final v = _c.value;
          return Stack(
            alignment: Alignment.center,
            children: [
              Container(
                width: s + s * 2 * v,
                height: s + s * 2 * v,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: widget.color.withValues(alpha: 0.45 * (1 - v)),
                ),
              ),
              Container(
                width: s,
                height: s,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: widget.color,
                  boxShadow: [BoxShadow(color: widget.color.withValues(alpha: 0.6), blurRadius: 6)],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Concentric rings that ripple outward forever.
class RippleRings extends StatefulWidget {
  const RippleRings({
    super.key,
    this.color = AppColors.lavender,
    this.size = 200,
    this.count = 3,
    this.period = const Duration(milliseconds: 3200),
    this.child,
  });

  final Color color;
  final double size;
  final int count;
  final Duration period;
  final Widget? child;

  @override
  State<RippleRings> createState() => _RippleRingsState();
}

class _RippleRingsState extends State<RippleRings> with SingleTickerProviderStateMixin, LoopingAnimation {
  late final AnimationController _c = AnimationController(vsync: this, duration: widget.period);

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
      width: widget.size,
      height: widget.size,
      child: CustomPaint(
        painter: _RipplePainter(_c, widget.color, widget.count),
        child: widget.child == null ? null : Center(child: widget.child),
      ),
    );
  }
}

class _RipplePainter extends CustomPainter {
  _RipplePainter(this.anim, this.color, this.count) : super(repaint: anim);
  final Animation<double> anim;
  final Color color;
  final int count;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final maxR = size.shortestSide / 2;
    for (var i = 0; i < count; i++) {
      final p = (anim.value + i / count) % 1;
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = color.withValues(alpha: 0.55 * (1 - p));
      canvas.drawCircle(c, maxR * (0.3 + 0.7 * p), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _RipplePainter old) => false;
}

/// Gently bobs its child up and down.
class Floating extends StatefulWidget {
  const Floating({super.key, required this.child, this.amplitude = 8, this.period = const Duration(seconds: 4)});
  final Widget child;
  final double amplitude;
  final Duration period;

  @override
  State<Floating> createState() => _FloatingState();
}

class _FloatingState extends State<Floating> with SingleTickerProviderStateMixin, LoopingAnimation {
  late final AnimationController _c = AnimationController(vsync: this, duration: widget.period);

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
      builder: (context, child) => Transform.translate(
        offset: Offset(0, math.sin(_c.value * math.pi * 2) * widget.amplitude),
        child: child,
      ),
      child: widget.child,
    );
  }
}

/// Accumulates a phase at a variable rate (e.g. heart beats per minute) so
/// waveforms stay continuous even when the rate changes.
class PhaseClock extends ChangeNotifier {
  double phase = 0;
  double time = 0;

  void advance(double dt, double ratePerMinute) {
    time += dt;
    phase += dt * ratePerMinute / 60;
    notifyListeners();
  }
}

/// Mixin that drives a [PhaseClock] from the shared [AmbientClock].
mixin PhaseClockMixin<T extends StatefulWidget> on State<T> {
  final PhaseClock clock = PhaseClock();
  double? _last;
  bool _running = false;

  double get clockRate;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final on = ambientMotionAllowed(context);
    if (on == _running) return;
    _running = on;
    _last = null;
    on ? AmbientClock.instance.subscribe(_onClock) : AmbientClock.instance.unsubscribe(_onClock);
  }

  void _onClock() {
    final now = AmbientClock.instance.seconds;
    final dt = _last == null ? 0.0 : (now - _last!).clamp(0.0, 0.1).toDouble();
    _last = now;
    clock.advance(dt, clockRate);
  }

  @override
  void dispose() {
    if (_running) AmbientClock.instance.unsubscribe(_onClock);
    clock.dispose();
    super.dispose();
  }
}
