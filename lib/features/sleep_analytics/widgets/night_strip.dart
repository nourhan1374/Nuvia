import 'package:material_ui/material_ui.dart';

import '../../../core/models/sleep_night.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/glass_card.dart';

/// Every recorded night as a date chip (newest on the right), with older /
/// newer buttons. Keeps the selected night scrolled into view, also when it
/// was picked somewhere else (the Month calendar, a Week bar).
class NightStrip extends StatefulWidget {
  const NightStrip({super.key, required this.nights, required this.selected, required this.onSelect});
  final List<SleepNight> nights; // index 0 = last night
  final int selected;
  final ValueChanged<int> onSelect;

  @override
  State<NightStrip> createState() => _NightStripState();
}

class _NightStripState extends State<NightStrip> {
  static const _extent = 62.0; // chip 54 + margins 8
  static const _pad = 4.0;
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _reveal(animate: false));
  }

  @override
  void didUpdateWidget(covariant NightStrip old) {
    super.didUpdateWidget(old);
    if (old.selected != widget.selected) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _reveal());
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// Centres the selected chip. The list is reversed, so offset 0 is the
  /// newest night at the right edge.
  void _reveal({bool animate = true}) {
    if (!mounted || !_scroll.hasClients) return;
    final p = _scroll.position;
    final target = (_pad + widget.selected * _extent + _extent / 2 - p.viewportDimension / 2)
        .clamp(p.minScrollExtent, p.maxScrollExtent)
        .toDouble();
    if ((target - p.pixels).abs() < 1) return;
    animate
        ? _scroll.animateTo(target, duration: const Duration(milliseconds: 450), curve: Curves.easeOutCubic)
        : _scroll.jumpTo(target);
  }

  @override
  Widget build(BuildContext context) {
    final n = widget.nights;
    final i = widget.selected;
    return SizedBox(
      height: 78,
      child: Row(
        children: [
          const SizedBox(width: 8),
          _Arrow(
            icon: Icons.chevron_left_rounded,
            tooltip: 'Older night',
            onTap: i < n.length - 1 ? () => widget.onSelect(i + 1) : null,
          ),
          Expanded(
            child: ShaderMask(
              // Soft fade at both edges so chips slide in and out.
              shaderCallback: (r) => const LinearGradient(
                colors: [Colors.transparent, Colors.white, Colors.white, Colors.transparent],
                stops: [0, 0.06, 0.94, 1],
              ).createShader(r),
              blendMode: BlendMode.dstIn,
              child: ListView.builder(
                controller: _scroll,
                reverse: true,
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: _pad),
                itemExtent: _extent,
                itemCount: n.length,
                itemBuilder: (context, k) => _DateChip(
                  night: n[k],
                  selected: k == i,
                  onTap: () => widget.onSelect(k),
                ),
              ),
            ),
          ),
          _Arrow(
            icon: Icons.chevron_right_rounded,
            tooltip: 'Newer night',
            onTap: i > 0 ? () => widget.onSelect(i - 1) : null,
          ),
          const SizedBox(width: 8),
        ],
      ),
    );
  }
}

class _Arrow extends StatelessWidget {
  const _Arrow({required this.icon, required this.tooltip, required this.onTap});
  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final on = onTap != null;
    return Semantics(
      button: true,
      enabled: on,
      label: tooltip,
      excludeSemantics: true,
      child: Tooltip(
        message: tooltip,
        child: Pressable(
          onTap: onTap,
          child: AnimatedOpacity(
            duration: const Duration(milliseconds: 200),
            opacity: on ? 1 : 0.3,
            child: Container(
              width: 32,
              height: 56,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                color: Colors.white.withValues(alpha: 0.05),
              ),
              child: Icon(icon, color: AppColors.textHi),
            ),
          ),
        ),
      ),
    );
  }
}

class _DateChip extends StatelessWidget {
  const _DateChip({required this.night, required this.selected, required this.onTap});
  final SleepNight night;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final d = night.date;
    return Semantics(
      button: true,
      selected: selected,
      label: '${weekdayLong[d.weekday - 1]} ${d.day} ${monthShort[d.month - 1]}, score ${night.score}',
      excludeSemantics: true,
      child: Pressable(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 350),
          curve: Curves.easeOutCubic,
          margin: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            gradient: selected ? AppColors.aurora : null,
            color: selected ? null : Colors.white.withValues(alpha: 0.05),
            boxShadow: selected ? [BoxShadow(color: AppColors.violet.withValues(alpha: 0.45), blurRadius: 14)] : null,
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    d.day == 1 ? monthShort[d.month - 1] : weekdayShort[d.weekday - 1],
                    style: AppText.body(11, color: selected ? Colors.white70 : AppColors.textLow, weight: FontWeight.w700),
                  ),
                  const SizedBox(height: 2),
                  Text('${d.day}', style: AppText.display(18, color: Colors.white)),
                  const SizedBox(height: 4),
                  Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: selected ? Colors.white : AppColors.score(night.score),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
