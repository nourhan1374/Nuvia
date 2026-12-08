import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/providers.dart';
import '../../core/models/user_profile.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/glass_card.dart';
import '../../core/widgets/mode_tile.dart';
import '../../core/widgets/motion.dart';
import '../../core/widgets/starfield_background.dart';
import 'auth_service.dart';
import 'auth_validators.dart';
import 'birth_date_picker.dart';
import 'dial_codes.dart';
import 'nationality_picker.dart';
import 'password_rules.dart';

class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  // Users:   1 account · 2 profile · 3 mode · 4 body + consent
  // Doctors: 1 account (email + password) — the account is created right there.
  int get _stepCount => _isDoctor ? 1 : 4;

  final _pc = PageController();
  final _accountForm = GlobalKey<FormState>();
  final _profileForm = GlobalKey<FormState>();

  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  final _first = TextEditingController();
  final _last = TextEditingController();
  final _birth = TextEditingController();
  final _nationality = TextEditingController();
  final _phone = TextEditingController();

  int _step = 0;
  int _height = 168;
  int _weight = 62;
  DateTime? _birthDate;
  Gender? _gender;
  String? _modeId;
  UserRole _role = UserRole.user;
  bool _consent = false;
  bool _loading = false;

  /// Doctors only give an email and a password: no profile, mode, body
  /// measurements, sleep or heart-rate data.
  bool get _isDoctor => _role == UserRole.doctor;

  /// Set when the service says this email is already registered.
  String? _takenEmail;

  @override
  void dispose() {
    _pc.dispose();
    _email.dispose();
    _password.dispose();
    _confirm.dispose();
    _first.dispose();
    _last.dispose();
    _birth.dispose();
    _nationality.dispose();
    _phone.dispose();
    super.dispose();
  }

  void _goTo(int step) {
    setState(() => _step = step);
    _pc.animateToPage(step, duration: const Duration(milliseconds: 550), curve: Curves.easeInOutCubic);
  }

  void _continueFromAccount() {
    FocusScope.of(context).unfocus();
    _takenEmail = null;
    if (!(_accountForm.currentState?.validate() ?? false)) return;
    if (ref.read(authServiceProvider).emailExists(_email.text)) {
      _takenEmail = _email.text.trim().toLowerCase();
      _accountForm.currentState?.validate(); // shows the "already exists" error
      return;
    }
    if (_isDoctor) {
      _create(); // doctors only need an email and a password
      return;
    }
    _goTo(1);
  }

  void _continueFromProfile() {
    FocusScope.of(context).unfocus();
    if (_profileForm.currentState?.validate() ?? false) _goTo(2);
  }

  void _continueFromMode() {
    if (_modeId == null) {
      showNuviaSnack(context, 'Please choose a mode to continue', icon: Icons.info_rounded);
      return;
    }
    _goTo(3);
  }

  Future<void> _pickBirthDate() async {
    FocusScope.of(context).unfocus();
    final picked = await showBirthDatePicker(context, selected: _birthDate);
    if (picked != null && mounted) {
      setState(() {
        _birthDate = picked;
        _birth.text = formatBirthDate(picked);
      });
    }
  }

  Future<void> _pickNationality() async {
    FocusScope.of(context).unfocus();
    final picked = await showNationalityPicker(
      context,
      selected: _nationality.text.isEmpty ? null : _nationality.text,
    );
    if (picked != null && mounted) {
      // The country code shows as a fixed prefix; the field itself holds digits only.
      setState(() => _nationality.text = picked);
    }
  }

  Future<void> _create() async {
    if (_loading) return; // ignore double taps
    if (!_isDoctor && !_consent) {
      showNuviaSnack(context, 'Please accept the data consent to continue', icon: Icons.info_rounded);
      return;
    }
    setState(() => _loading = true);
    final profile = _isDoctor
        ? UserProfile.empty.copyWith(email: _email.text.trim(), role: UserRole.doctor)
        : UserProfile(
            firstName: _first.text.trim(),
            lastName: _last.text.trim(),
            email: _email.text.trim(),
            birthDate: _birthDate,
            nationality: _nationality.text.trim(),
            phone: buildPhone(_phone.text, _nationality.text.trim()),
            heightCm: _height,
            weightKg: _weight,
            gender: _gender,
          );
    final result = await ref.read(authServiceProvider).register(
          email: _email.text,
          password: _password.text,
          profile: profile,
        );
    if (!mounted) return;
    setState(() => _loading = false);
    if (!result.success) {
      _takenEmail = _email.text.trim().toLowerCase();
      _goTo(0);
      showNuviaSnack(context, result.error!, icon: Icons.error_rounded);
      return;
    }
    if (_isDoctor) {
      // Doctors have no mattress and no sleep of their own: straight to their dashboard.
      showNuviaSnack(context, 'Doctor account created. Welcome!');
      context.go('/doctor');
      return;
    }
    // Apply the mode picked during sign-up.
    final mode = ref.read(userModesProvider).firstWhere((m) => m.id == _modeId);
    ref.read(authServiceProvider).setMode(mode.id, goalHours: mode.defaultGoalHours);
    showNuviaSnack(context, 'Account created. Welcome, ${profile.firstName}!');
    context.go('/pair');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: StarfieldBackground(
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 24, 0),
                child: Row(
                  children: [
                    CircleIconButton(
                      icon: Icons.arrow_back_rounded,
                      onTap: () {
                        if (_step == 0) {
                          context.pop();
                        } else {
                          _goTo(_step - 1);
                        }
                      },
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: Stack(
                          children: [
                            Container(height: 6, color: Colors.white.withValues(alpha: 0.08)),
                            AnimatedFractionallySizedBox(
                              duration: const Duration(milliseconds: 600),
                              curve: Curves.easeOutCubic,
                              alignment: Alignment.centerLeft,
                              widthFactor: (_step + 1) / _stepCount,
                              child: Container(
                                height: 6,
                                decoration: const BoxDecoration(gradient: AppColors.aurora),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text('${_step + 1}/$_stepCount', style: AppText.body(13, weight: FontWeight.w700)),
                  ],
                ),
              ),
              Expanded(
                child: PageView(
                  controller: _pc,
                  physics: const NeverScrollableScrollPhysics(),
                  children: _isDoctor
                      ? [_accountStep()]
                      : [_accountStep(), _profileStep(), _modeStep(), _bodyStep()],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ───────────── Step 1 · account ─────────────
  Widget _accountStep() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: AutofillGroup(
        child: Form(
          key: _accountForm,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              FadeSlideIn(child: Text('Create your account', style: AppText.display(28))),
              const SizedBox(height: 6),
              FadeSlideIn(
                delay: stagger(1),
                child: Text('Enter your email address and create a strong password.', style: AppText.body(15)),
              ),
              const SizedBox(height: 22),
              FadeSlideIn(
                delay: stagger(2),
                child: Row(
                  children: [
                    Expanded(
                      child: _RoleCard(
                        icon: Icons.bedtime_rounded,
                        title: 'I sleep on NUVIA',
                        subtitle: 'Track my own sleep',
                        selected: !_isDoctor,
                        onTap: () => setState(() => _role = UserRole.user),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _RoleCard(
                        icon: Icons.medical_services_rounded,
                        title: 'I\'m a doctor',
                        subtitle: 'Follow my patients',
                        selected: _isDoctor,
                        onTap: () => setState(() => _role = UserRole.doctor),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              FadeSlideIn(
                delay: stagger(3),
                child: GlassCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      NuviaTextField(
                        controller: _email,
                        label: 'Email address',
                        hint: 'name@example.com',
                        icon: Icons.alternate_email_rounded,
                        keyboardType: TextInputType.emailAddress,
                        textInputAction: TextInputAction.next,
                        autofillHints: const [AutofillHints.email],
                        inputFormatters: const [LowercaseEmailFormatter()],
                        validator: (v) {
                          final base = validateEmail(v);
                          if (base != null) return base;
                          if (_takenEmail != null && v!.trim().toLowerCase() == _takenEmail) {
                            return 'An account with this email already exists';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 14),
                      NuviaTextField(
                        controller: _password,
                        label: 'Password',
                        icon: Icons.lock_rounded,
                        obscure: true,
                        textInputAction: TextInputAction.next,
                        autofillHints: const [AutofillHints.newPassword],
                        inputFormatters: [LengthLimitingTextInputFormatter(64)],
                        validator: validateNewPassword,
                      ),
                      PasswordRulesChecklist(controller: _password),
                      const SizedBox(height: 10),
                      NuviaTextField(
                        controller: _confirm,
                        label: 'Confirm password',
                        icon: Icons.lock_outline_rounded,
                        obscure: true,
                        textInputAction: TextInputAction.done,
                        autofillHints: const [AutofillHints.newPassword],
                        inputFormatters: [LengthLimitingTextInputFormatter(64)],
                        onSubmitted: (_) => _continueFromAccount(),
                        validator: (v) {
                          if ((v ?? '').isEmpty) return 'Please confirm your password';
                          if (v != _password.text) return 'Passwords don\'t match';
                          return null;
                        },
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),
              GradientButton(
                label: _isDoctor ? 'Create doctor account' : 'Continue',
                icon: _isDoctor ? null : Icons.arrow_forward_rounded,
                loading: _isDoctor && _loading,
                onPressed: _continueFromAccount,
              ),
              if (_isDoctor) ...[
                const SizedBox(height: 10),
                Text(
                  'By creating a doctor account you agree to keep shared patient data confidential. '
                  'NUVIA is not a medical device.',
                  textAlign: TextAlign.center,
                  style: AppText.body(12, color: AppColors.textLow, height: 1.45),
                ),
              ],
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text('Already have an account?', style: AppText.body(14)),
                  TextButton(
                    onPressed: () => context.pop(),
                    child: Text(
                      'Sign in',
                      style: AppText.body(14, color: AppColors.textHi, weight: FontWeight.w800),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ───────────── Step 2 · profile ─────────────
  Widget _profileStep() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: AutofillGroup(
        child: Form(
          key: _profileForm,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Create your profile', style: AppText.display(28)),
              const SizedBox(height: 6),
              Text('Tell us a little about you.', style: AppText.body(15)),
              const SizedBox(height: 26),
              GlassCard(
                child: Column(
                  children: [
                    NuviaTextField(
                      controller: _first,
                      label: 'First name',
                      icon: Icons.person_rounded,
                      textInputAction: TextInputAction.next,
                      textCapitalization: TextCapitalization.words,
                      autofillHints: const [AutofillHints.givenName],
                      inputFormatters: [LengthLimitingTextInputFormatter(40)],
                      validator: (v) => validateName(v, label: 'first name'),
                    ),
                    const SizedBox(height: 14),
                    NuviaTextField(
                      controller: _last,
                      label: 'Last name',
                      icon: Icons.person_outline_rounded,
                      textInputAction: TextInputAction.next,
                      textCapitalization: TextCapitalization.words,
                      autofillHints: const [AutofillHints.familyName],
                      inputFormatters: [LengthLimitingTextInputFormatter(40)],
                      validator: (v) => validateName(v, label: 'last name'),
                    ),
                    const SizedBox(height: 14),
                    FormField<Gender>(
                      initialValue: _gender,
                      validator: validateGender,
                      builder: (field) => Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Gender', style: AppText.body(13, weight: FontWeight.w700)),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              for (final g in Gender.values) ...[
                                if (g != Gender.values.first) const SizedBox(width: 12),
                                Expanded(
                                  child: _GenderOption(
                                    gender: g,
                                    selected: _gender == g,
                                    onTap: () {
                                      FocusScope.of(context).unfocus();
                                      setState(() => _gender = g);
                                      field.didChange(g);
                                    },
                                  ),
                                ),
                              ],
                            ],
                          ),
                          if (field.hasError) ...[
                            const SizedBox(height: 6),
                            Text(field.errorText!, style: AppText.body(11.5, color: AppColors.coral)),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    NuviaTextField(
                      controller: _birth,
                      label: 'Birth date',
                      icon: Icons.cake_rounded,
                      readOnly: true,
                      onTap: _pickBirthDate,
                      trailing: const Icon(Icons.calendar_month_rounded, color: AppColors.textLow),
                      validator: (_) => validateBirthDate(_birthDate),
                    ),
                    const SizedBox(height: 14),
                    NuviaTextField(
                      controller: _nationality,
                      label: 'Nationality',
                      icon: Icons.flag_rounded,
                      readOnly: true,
                      onTap: _pickNationality,
                      trailing: const Icon(Icons.arrow_drop_down_rounded, color: AppColors.textLow),
                      validator: (v) => validateRequired(v, 'Please select your nationality'),
                    ),
                    const SizedBox(height: 14),
                    NuviaTextField(
                      controller: _phone,
                      label: 'Phone number',
                      icon: Icons.phone_rounded,
                      keyboardType: TextInputType.number,
                      textDirection: TextDirection.ltr,
                      prefixText: dialPrefixFor(_nationality.text),
                      hint: _nationality.text.isEmpty
                          ? 'Pick your nationality first'
                          : '${phoneDigitsAfterCode(dialCodeFor(_nationality.text))} numbers',
                      textInputAction: TextInputAction.done,
                      autofillHints: const [AutofillHints.telephoneNumber],
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly, // numbers only
                        LengthLimitingTextInputFormatter(phoneDigitsAfterCode(dialCodeFor(_nationality.text))),
                      ],
                      onSubmitted: (_) => _continueFromProfile(),
                      validator: (v) => validatePhoneDigits(v, dialCode: dialCodeFor(_nationality.text)),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              GradientButton(label: 'Continue', icon: Icons.arrow_forward_rounded, onPressed: _continueFromProfile),
            ],
          ),
        ),
      ),
    );
  }

  // ───────────── Step 3 · choose a mode ─────────────
  Widget _modeStep() {
    // Doctor mode is for doctor accounts only, and Standard isn't offered at
    // sign-up: new users pick the program that fits them.
    final modes = ref.watch(userModesProvider).where((m) => m.id != 'standard').toList();
    // The modes don't all fit on a phone, so the list scrolls and Continue stays
    // pinned below it (it used to sit after the last mode, off-screen).
    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Choose your mode', style: AppText.display(28)),
                const SizedBox(height: 6),
                Text('Pick the program that fits your life. You can change it any time.', style: AppText.body(15)),
                const SizedBox(height: 22),
                for (final m in modes) ...[
                  ModeTile(
                    mode: m,
                    selected: m.id == _modeId,
                    onTap: () => setState(() => _modeId = m.id),
                  ),
                  const SizedBox(height: 10),
                ],
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
          child: GradientButton(label: 'Continue', icon: Icons.arrow_forward_rounded, onPressed: _continueFromMode),
        ),
      ],
    );
  }

  // ───────────── Step 4 · body measurements + consent (users) ─────────────
  Widget _bodyStep() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Body measurements', style: AppText.display(28)),
          const SizedBox(height: 6),
          Text('These help NUVIA personalise your baseline and estimates.', style: AppText.body(15)),
          const SizedBox(height: 24),
          _Stepper(label: 'Height', unit: 'cm', value: _height, min: 80, max: 220, icon: Icons.height_rounded, color: AppColors.teal, onChanged: (v) => setState(() => _height = v)),
          const SizedBox(height: 12),
          _Stepper(label: 'Weight', unit: 'kg', value: _weight, min: 15, max: 200, icon: Icons.monitor_weight_rounded, color: AppColors.lavender, onChanged: (v) => setState(() => _weight = v)),
          const SizedBox(height: 18),
          _consentRow(
            'I agree that NUVIA may process my sleep and sensor data to provide estimates and insights. '
            'NUVIA is not a medical device.',
          ),
          const SizedBox(height: 26),
          GradientButton(label: 'Create account', loading: _loading, onPressed: _create),
        ],
      ),
    );
  }

  Widget _consentRow(String text) {
    return Pressable(
      onTap: () => setState(() => _consent = !_consent),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              gradient: _consent ? AppColors.aurora : null,
              border: Border.all(color: _consent ? Colors.transparent : AppColors.textLow),
            ),
            child: AnimatedScale(
              scale: _consent ? 1 : 0,
              duration: const Duration(milliseconds: 250),
              curve: Curves.easeOutBack,
              child: const Icon(Icons.check_rounded, size: 16, color: Colors.white),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(child: Text(text, style: AppText.body(13, height: 1.45))),
        ],
      ),
    );
  }
}

/// "I sleep on NUVIA" / "I'm a doctor" choice on the first sign-up step.
class _RoleCard extends StatelessWidget {
  const _RoleCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      radius: 20,
      borderColor: selected ? AppColors.lavender : null,
      glow: selected ? AppColors.violet : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: selected ? AppColors.teal : AppColors.textLow, size: 22),
              const Spacer(),
              AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                width: 18,
                height: 18,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: selected ? AppColors.aurora : null,
                  border: Border.all(color: selected ? Colors.transparent : AppColors.textLow),
                ),
                child: selected ? const Icon(Icons.check_rounded, size: 12, color: Colors.white) : null,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(title, style: AppText.body(14, color: AppColors.textHi, weight: FontWeight.w800)),
          const SizedBox(height: 2),
          Text(subtitle, style: AppText.body(11.5)),
        ],
      ),
    );
  }
}

/// One "Male" / "Female" choice on the profile step.
class _GenderOption extends StatelessWidget {
  const _GenderOption({required this.gender, required this.selected, required this.onTap});

  final Gender gender;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          color: Colors.white.withValues(alpha: selected ? 0.10 : 0.04),
          border: Border.all(color: selected ? AppColors.lavender : Colors.white.withValues(alpha: 0.12)),
        ),
        child: Row(
          children: [
            Icon(
              gender == Gender.male ? Icons.male_rounded : Icons.female_rounded,
              color: selected ? AppColors.teal : AppColors.textLow,
              size: 22,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                gender.label,
                style: AppText.body(14, color: selected ? AppColors.textHi : AppColors.textMid, weight: FontWeight.w700),
              ),
            ),
            AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              width: 18,
              height: 18,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: selected ? AppColors.aurora : null,
                border: Border.all(color: selected ? Colors.transparent : AppColors.textLow),
              ),
              child: selected ? const Icon(Icons.check_rounded, size: 12, color: Colors.white) : null,
            ),
          ],
        ),
      ),
    );
  }
}

class _Stepper extends StatelessWidget {
  const _Stepper({
    required this.label,
    required this.unit,
    required this.value,
    required this.min,
    required this.max,
    required this.icon,
    required this.color,
    required this.onChanged,
  });

  final String label;
  final String unit;
  final int value;
  final int min;
  final int max;
  final IconData icon;
  final Color color;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    Widget btn(IconData i, int delta) => Pressable(
          onTap: () => onChanged((value + delta).clamp(min, max)),
          child: Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white.withValues(alpha: 0.07)),
            child: Icon(i, color: AppColors.textHi, size: 18),
          ),
        );
    return GlassCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        children: [
          IconBubble(icon, color: color),
          const SizedBox(width: 14),
          Expanded(child: Text(label, style: AppText.body(15, color: AppColors.textHi, weight: FontWeight.w700))),
          btn(Icons.remove_rounded, -1),
          SizedBox(
            width: 78,
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 180),
              transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
              child: Column(
                key: ValueKey(value),
                children: [
                  Text('$value', style: AppText.display(20)),
                  Text(unit, style: AppText.body(11, color: AppColors.textLow)),
                ],
              ),
            ),
          ),
          btn(Icons.add_rounded, 1),
        ],
      ),
    );
  }
}
