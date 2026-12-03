import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/motion.dart';
import '../../core/widgets/starfield_background.dart';
import 'auth_validators.dart';

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  bool _loading = false;
  bool _sent = false;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    FocusScope.of(context).unfocus();
    if (!(_form.currentState?.validate() ?? false)) return;
    setState(() => _loading = true);
    await Future<void>.delayed(const Duration(milliseconds: 1200));
    if (!mounted) return;
    setState(() {
      _loading = false;
      _sent = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: StarfieldBackground(
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CircleIconButton(icon: Icons.arrow_back_rounded, onTap: () => context.pop()),
                Expanded(
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 500),
                    switchInCurve: Curves.easeOutCubic,
                    transitionBuilder: (child, a) => FadeTransition(
                      opacity: a,
                      child: SlideTransition(
                        position: Tween(begin: const Offset(0, 0.06), end: Offset.zero).animate(a),
                        child: child,
                      ),
                    ),
                    child: _sent ? _success() : _formView(),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _formView() {
    return SingleChildScrollView(
      key: const ValueKey('form'),
      child: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 40),
            const IconBubble(Icons.key_rounded, color: AppColors.amber, size: 64),
            const SizedBox(height: 24),
            Text('Forgot your password?', style: AppText.display(28)),
            const SizedBox(height: 8),
            Text('Enter your email and we\'ll send you a link to reset it.', style: AppText.body(15, height: 1.5)),
            const SizedBox(height: 28),
            NuviaTextField(
              controller: _email,
              label: 'Email',
              icon: Icons.alternate_email_rounded,
              keyboardType: TextInputType.emailAddress,
              inputFormatters: const [LowercaseEmailFormatter()],
              validator: validateEmail,
            ),
            const SizedBox(height: 24),
            GradientButton(label: 'Send reset link', loading: _loading, onPressed: _send),
          ],
        ),
      ),
    );
  }

  Widget _success() {
    return Center(
      key: const ValueKey('sent'),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: const Duration(milliseconds: 900),
            curve: Curves.elasticOut,
            builder: (context, v, child) => Transform.scale(scale: v, child: child),
            child: RippleRings(
              size: 180,
              color: AppColors.teal,
              child: Container(
                width: 90,
                height: 90,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: const LinearGradient(colors: [AppColors.teal, AppColors.sky]),
                  boxShadow: [BoxShadow(color: AppColors.teal.withValues(alpha: 0.5), blurRadius: 30)],
                ),
                child: const Icon(Icons.mark_email_read_rounded, color: Colors.white, size: 42),
              ),
            ),
          ),
          const SizedBox(height: 20),
          Text('Check your inbox', style: AppText.display(26)),
          const SizedBox(height: 8),
          Text(
            'We sent a reset link to\n${_email.text.trim()}',
            textAlign: TextAlign.center,
            style: AppText.body(15, height: 1.5),
          ),
          const SizedBox(height: 30),
          GradientButton(label: 'Back to sign in', onPressed: () => context.go('/login')),
        ],
      ),
    );
  }
}
