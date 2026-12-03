import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/glass_card.dart';
import '../../core/widgets/motion.dart';
import '../../core/widgets/nuvia_logo.dart';
import '../../core/widgets/starfield_background.dart';
import 'auth_service.dart';
import 'auth_validators.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _loading = false;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_loading) return; // ignore double taps
    FocusScope.of(context).unfocus();
    if (!(_form.currentState?.validate() ?? false)) return;
    setState(() => _loading = true);
    final result =
        await ref.read(authServiceProvider).login(_email.text, _password.text);
    if (!mounted) return;
    setState(() => _loading = false);
    if (!result.success) {
      showNuviaSnack(context, result.error!, icon: Icons.error_rounded);
      return;
    }
    // Doctor accounts open their own dashboard; everyone else lands on Home.
    context.go(ref.read(userProvider).isDoctor ? '/doctor' : '/home');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: StarfieldBackground(
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
            child: AutofillGroup(
              child: Form(
                key: _form,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 24),
                    const Center(child: Floating(child: FullMoon(size: 110))),
                    const SizedBox(height: 8),
                    const Center(child: NuviaWordmark(size: 18)),
                    const SizedBox(height: 36),
                    FadeSlideIn(
                      delay: stagger(0),
                      child: Text('Welcome back', style: AppText.display(30)),
                    ),
                    const SizedBox(height: 6),
                    FadeSlideIn(
                      delay: stagger(1),
                      child: Text('Sign in to see how you slept.',
                          style: AppText.body(15)),
                    ),
                    const SizedBox(height: 28),
                    FadeSlideIn(
                      delay: stagger(2),
                      child: GlassCard(
                        padding: const EdgeInsets.all(18),
                        child: Column(
                          children: [
                            NuviaTextField(
                              controller: _email,
                              label: 'Email',
                              icon: Icons.alternate_email_rounded,
                              keyboardType: TextInputType.emailAddress,
                              textInputAction: TextInputAction.next,
                              autofillHints: const [AutofillHints.email],
                              inputFormatters: const [LowercaseEmailFormatter()],
                              validator: validateEmail,
                            ),
                            const SizedBox(height: 14),
                            NuviaTextField(
                              controller: _password,
                              label: 'Password',
                              icon: Icons.lock_rounded,
                              obscure: true,
                              textInputAction: TextInputAction.done,
                              autofillHints: const [AutofillHints.password],
                              onSubmitted: (_) => _submit(),
                              validator: validateLoginPassword,
                            ),
                            Align(
                              alignment: Alignment.centerRight,
                              child: TextButton(
                                onPressed: () => context.push('/forgot'),
                                child: Text(
                                  'Forgot password?',
                                  style: AppText.body(13,
                                      color: AppColors.lavender,
                                      weight: FontWeight.w700),
                                ),
                              ),
                            ),
                            const SizedBox(height: 6),
                            GradientButton(
                                label: 'Sign in',
                                loading: _loading,
                                onPressed: _submit),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 22),
                    FadeSlideIn(
                      delay: stagger(3),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text('New to NUVIA?', style: AppText.body(14)),
                          TextButton(
                            onPressed: () => context.push('/register'),
                            child: Text(
                              'Create account',
                              style: AppText.body(14,
                                  color: AppColors.textHi,
                                  weight: FontWeight.w800),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
