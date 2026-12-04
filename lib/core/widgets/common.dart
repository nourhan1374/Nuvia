import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import 'glass_card.dart';

class GradientButton extends StatelessWidget {
  const GradientButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.loading = false,
    this.gradient = AppColors.aurora,
    this.height = 56,
    this.expand = true,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool loading;
  final Gradient gradient;
  final double height;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null && !loading;
    return Pressable(
      onTap: enabled ? onPressed : null,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 200),
        opacity: onPressed == null ? 0.5 : 1,
        child: Container(
          height: height,
          width: expand ? double.infinity : null,
          padding: const EdgeInsets.symmetric(horizontal: 24),
          decoration: BoxDecoration(
            gradient: gradient,
            borderRadius: BorderRadius.circular(18),
            boxShadow: [
              BoxShadow(
                color: gradient.colors.first.withValues(alpha: 0.45),
                blurRadius: 24,
                spreadRadius: -6,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          alignment: Alignment.center,
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 250),
            transitionBuilder: (child, a) => ScaleTransition(scale: a, child: FadeTransition(opacity: a, child: child)),
            child: loading
                ? const SizedBox(
                    key: ValueKey('loading'),
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white),
                  )
                : FittedBox(
                    key: const ValueKey('label'),
                    fit: BoxFit.scaleDown,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (icon != null) ...[Icon(icon, color: Colors.white, size: 20), const SizedBox(width: 8)],
                        Text(label, style: AppText.button),
                      ],
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

class OutlineButtonX extends StatelessWidget {
  const OutlineButtonX({super.key, required this.label, required this.onPressed, this.icon, this.color});
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = color ?? AppColors.textHi;
    return Pressable(
      onTap: onPressed,
      child: Container(
        height: 54,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: c.withValues(alpha: 0.35)),
          color: c.withValues(alpha: 0.05),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[Icon(icon, color: c, size: 19), const SizedBox(width: 8)],
              Text(label, style: AppText.button.copyWith(color: c)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Text field with an animated glow when focused.
class NuviaTextField extends StatefulWidget {
  const NuviaTextField({
    super.key,
    required this.controller,
    required this.label,
    required this.icon,
    this.obscure = false,
    this.keyboardType,
    this.validator,
    this.textInputAction,
    this.inputFormatters,
    this.onChanged,
    this.onSubmitted,
    this.readOnly = false,
    this.onTap,
    this.trailing,
    this.autofillHints,
    this.textCapitalization = TextCapitalization.none,
    this.hint,
    this.helper,
    this.textDirection,
    this.prefixText,
  });

  final TextEditingController controller;
  final String label;
  final IconData icon;
  final bool obscure;
  final TextInputType? keyboardType;
  final String? Function(String?)? validator;
  final TextInputAction? textInputAction;
  final List<TextInputFormatter>? inputFormatters;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;

  /// Read-only fields (e.g. a picker) still show the label, icon and errors.
  final bool readOnly;
  final VoidCallback? onTap;

  /// Shown at the end of the field when [obscure] is false (e.g. a dropdown arrow).
  final Widget? trailing;
  final Iterable<String>? autofillHints;
  final TextCapitalization textCapitalization;

  /// Faint example shown inside the field while it is focused and empty.
  final String? hint;

  /// Instruction shown under the field (replaced by the error when invalid).
  final String? helper;

  /// Force a direction (e.g. LTR for phone numbers and emails inside RTL text).
  final TextDirection? textDirection;

  /// Fixed text before the input that the user can't edit (e.g. "+20 ").
  final String? prefixText;

  @override
  State<NuviaTextField> createState() => _NuviaTextFieldState();
}

class _NuviaTextFieldState extends State<NuviaTextField> {
  late final Map<Type, Action<Intent>> _noClipboard = {
    CopySelectionTextIntent: CallbackAction<CopySelectionTextIntent>(onInvoke: (_) => null),
    PasteTextIntent: CallbackAction<PasteTextIntent>(onInvoke: (_) => null),
  };

  final _focus = FocusNode();
  bool _focused = false;
  bool _hidden = true;

  @override
  void initState() {
    super.initState();
    _focus.addListener(() => setState(() => _focused = _focus.hasFocus));
  }

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOut,
      padding: const EdgeInsets.symmetric(horizontal: 4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        color: Colors.white.withValues(alpha: _focused ? 0.08 : 0.045),
        border: Border.all(
          color: _focused ? AppColors.lavender : Colors.white.withValues(alpha: 0.08),
          width: _focused ? 1.4 : 1,
        ),
        boxShadow: _focused
            ? [BoxShadow(color: AppColors.violet.withValues(alpha: 0.3), blurRadius: 18, spreadRadius: -4)]
            : const [],
      ),
      // Password fields: copy, cut and paste are blocked (long-press menu and
      // Ctrl/Cmd+C/X/V), even while the password is shown with the eye button.
      child: Actions(
        actions: widget.obscure ? _noClipboard : const <Type, Action<Intent>>{},
        child: TextFormField(
        controller: widget.controller,
        focusNode: _focus,
        enableInteractiveSelection: !widget.obscure,
        obscureText: widget.obscure && _hidden,
        keyboardType: widget.keyboardType,
        textInputAction: widget.textInputAction,
        validator: widget.validator,
        inputFormatters: widget.inputFormatters,
        onChanged: widget.onChanged,
        onFieldSubmitted: widget.onSubmitted,
        readOnly: widget.readOnly,
        onTap: widget.onTap,
        autofillHints: widget.autofillHints,
        textCapitalization: widget.textCapitalization,
        textDirection: widget.textDirection,
        cursorColor: AppColors.lavender,
        style: AppText.body(15, color: AppColors.textHi, weight: FontWeight.w600),
        decoration: InputDecoration(
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
          errorBorder: InputBorder.none,
          focusedErrorBorder: InputBorder.none,
          labelText: widget.label,
          hintText: widget.hint,
          prefixText: widget.prefixText,
          prefixStyle: AppText.body(15, color: AppColors.textMid, weight: FontWeight.w700),
          hintStyle: AppText.body(14, color: AppColors.textLow.withValues(alpha: 0.6)),
          helperText: widget.helper,
          helperStyle: AppText.body(11.5, color: AppColors.textLow),
          labelStyle: AppText.body(14, color: AppColors.textLow),
          floatingLabelStyle: AppText.body(13, color: AppColors.lavender, weight: FontWeight.w700),
          errorStyle: AppText.body(11.5, color: AppColors.coral),
          prefixIcon: AnimatedSwitcher(
            duration: const Duration(milliseconds: 200),
            child: Icon(
              widget.icon,
              key: ValueKey(_focused),
              color: _focused ? AppColors.lavender : AppColors.textLow,
              size: 20,
            ),
          ),
          suffixIcon: widget.obscure
              ? IconButton(
                  onPressed: () => setState(() => _hidden = !_hidden),
                  icon: Icon(
                    _hidden ? Icons.visibility_rounded : Icons.visibility_off_rounded,
                    color: AppColors.textLow,
                    size: 20,
                  ),
                )
              : widget.trailing,
          contentPadding: const EdgeInsets.symmetric(vertical: 18, horizontal: 4),
        ),
      ),
      ),
    );
  }
}

class SectionHeader extends StatelessWidget {
  const SectionHeader(this.title, {super.key, this.action, this.onAction, this.padding = const EdgeInsets.fromLTRB(4, 26, 4, 12)});
  final String title;
  final String? action;
  final VoidCallback? onAction;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding,
      child: Row(
        children: [
          Expanded(child: Text(title, style: AppText.display(17))),
          if (action != null)
            Pressable(
              onTap: onAction,
              child: Text(action!, style: AppText.body(13, color: AppColors.lavender, weight: FontWeight.w700)),
            ),
        ],
      ),
    );
  }
}

/// Segmented control with a sliding gradient pill.
class SegmentedPill extends StatelessWidget {
  const SegmentedPill({super.key, required this.options, required this.index, required this.onChanged, this.height = 44});
  final List<String> options;
  final int index;
  final ValueChanged<int> onChanged;
  final double height;

  @override
  Widget build(BuildContext context) {
    final n = options.length;
    return Container(
      height: height,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(height / 2),
        border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
      ),
      child: Stack(
        children: [
          AnimatedAlign(
            duration: const Duration(milliseconds: 380),
            curve: Curves.easeOutBack,
            alignment: Alignment(n == 1 ? 0 : -1 + 2 * index / (n - 1), 0),
            child: FractionallySizedBox(
              widthFactor: 1 / n,
              heightFactor: 1,
              child: Container(
                decoration: BoxDecoration(
                  gradient: AppColors.aurora,
                  borderRadius: BorderRadius.circular(height / 2),
                  boxShadow: [BoxShadow(color: AppColors.violet.withValues(alpha: 0.4), blurRadius: 12, spreadRadius: -2)],
                ),
              ),
            ),
          ),
          Row(
            children: [
              for (var i = 0; i < n; i++)
                Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => onChanged(i),
                    child: Center(
                      child: AnimatedDefaultTextStyle(
                        duration: const Duration(milliseconds: 250),
                        style: AppText.body(
                          13,
                          weight: FontWeight.w700,
                          color: i == index ? Colors.white : AppColors.textLow,
                        ),
                        child: Text(options[i]),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class ChipTag extends StatelessWidget {
  const ChipTag(this.text, {super.key, this.color = AppColors.lavender, this.icon});
  final String text;
  final Color color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[Icon(icon, size: 13, color: color), const SizedBox(width: 5)],
          Text(text, style: AppText.body(11.5, weight: FontWeight.w700, color: color)),
        ],
      ),
    );
  }
}

/// Round icon in a tinted, glowing bubble.
class IconBubble extends StatelessWidget {
  const IconBubble(this.icon, {super.key, this.color = AppColors.lavender, this.size = 40});
  final IconData icon;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(colors: [color.withValues(alpha: 0.35), color.withValues(alpha: 0.10)]),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Icon(icon, color: color, size: size * 0.5),
    );
  }
}

/// Circular glass back / action button.
class CircleIconButton extends StatelessWidget {
  const CircleIconButton({super.key, required this.icon, required this.onTap, this.badge = 0, this.tooltip});
  final IconData icon;
  final VoidCallback onTap;
  final int badge;

  /// What the button does, shown on long-press / hover and read by screen
  /// readers. Common icons get a label automatically (see [_labelFor]).
  final String? tooltip;

  static String? _labelFor(IconData i) {
    if (i == Icons.arrow_back_rounded || i == Icons.arrow_back) return 'Back';
    if (i == Icons.close_rounded || i == Icons.close) return 'Close';
    if (i == Icons.notifications_rounded) return 'Notifications';
    if (i == Icons.edit_rounded) return 'Edit';
    if (i == Icons.person_rounded) return 'Profile';
    if (i == Icons.ios_share_rounded || i == Icons.share_rounded) return 'Share or export';
    if (i == Icons.push_pin_rounded) return 'Unpin patient';
    if (i == Icons.push_pin_outlined) return 'Pin patient';
    if (i == Icons.call_rounded) return 'Call';
    if (i == Icons.monitor_heart_rounded) return 'Open patient dashboard';
    if (i == Icons.more_horiz_rounded || i == Icons.more_vert_rounded) return 'More options';
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final label = tooltip ?? _labelFor(icon);
    final button = _button();
    if (label == null) return button;
    return Semantics(
      button: true,
      label: badge > 0 ? '$label, $badge new' : label,
      excludeSemantics: true,
      child: Tooltip(message: label, child: button),
    );
  }

  Widget _button() {
    return Pressable(
      onTap: onTap,
      child: SizedBox(
        width: 46,
        height: 46,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.06),
                border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
              ),
              child: Icon(icon, color: AppColors.textHi, size: 21),
            ),
            if (badge > 0)
              Positioned(
                right: -2,
                top: -2,
                child: TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: 1),
                  duration: const Duration(milliseconds: 700),
                  curve: Curves.elasticOut,
                  builder: (context, v, child) => Transform.scale(scale: v, child: child),
                  child: Container(
                    padding: const EdgeInsets.all(5),
                    decoration: const BoxDecoration(color: AppColors.coral, shape: BoxShape.circle),
                    child: Text('$badge', style: AppText.body(11, weight: FontWeight.w800, color: Colors.white)),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

String two(int n) => n.toString().padLeft(2, '0');
String hhmm(DateTime d) => '${two(d.hour)}:${two(d.minute)}';
String tod(TimeOfDay t) => '${two(t.hour)}:${two(t.minute)}';
const weekdayShort = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const weekdayLong = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
const monthShort = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

void showNuviaSnack(BuildContext context, String text, {IconData icon = Icons.check_circle_rounded}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      behavior: SnackBarBehavior.floating,
      backgroundColor: AppColors.surfaceHi,
      margin: const EdgeInsets.fromLTRB(20, 0, 20, 110),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      content: Row(children: [
        Icon(icon, color: AppColors.teal, size: 20),
        const SizedBox(width: 10),
        Expanded(child: Text(text, style: AppText.body(13.5, color: AppColors.textHi))),
      ]),
    ));
}

/// Opens a bottom sheet in NUVIA's one sheet style: a floating rounded card
/// on the card blue, above the bottom navigation bar. [builder] supplies the
/// content with its own padding; [NuviaSheet] draws the card around it.
Future<T?> showNuviaSheet<T>(BuildContext context, {required WidgetBuilder builder}) =>
    showModalBottomSheet<T>(
      context: context,
      useRootNavigator: true, // otherwise the tab bar covers the bottom of the sheet
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (c) => NuviaSheet(child: builder(c)),
    );

/// The card every bottom sheet sits in. Lifts above the keyboard.
class NuviaSheet extends StatelessWidget {
  const NuviaSheet({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: mq.viewInsets.bottom),
      child: Container(
        margin: const EdgeInsets.all(10),
        constraints: BoxConstraints(maxHeight: (mq.size.height - mq.viewInsets.bottom) * 0.9),
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(30),
          border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
        ),
        // The keyboard space is handled here, so the content doesn't add it again.
        child: MediaQuery.removeViewInsets(
          context: context,
          removeBottom: true,
          child: SafeArea(top: false, child: child),
        ),
      ),
    );
  }
}

/// The small grab bar at the top of a sheet.
class SheetHandle extends StatelessWidget {
  const SheetHandle({super.key});

  @override
  Widget build(BuildContext context) => Center(
        child: Container(
          width: 40,
          height: 4,
          decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(4)),
        ),
      );
}
