import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/providers.dart';
import '../../core/export/csv_export.dart';
import '../../core/export/sleep_csv.dart';
import '../../core/models/user_profile.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/glass_card.dart';
import '../../core/widgets/motion.dart';
import '../../core/widgets/sensor_chart.dart';
import '../../core/widgets/starfield_background.dart';
import 'auth_service.dart';
import 'auth_validators.dart';
import 'birth_date_picker.dart';
import 'dial_codes.dart';
import 'nationality_picker.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(userProvider);
    final devices = ref.watch(devicesProvider);
    final settings = ref.watch(settingsProvider);
    final lang = ref.watch(languageProvider);
    final metric = settings['metric_units'] ?? true;

    Widget toggle(String key, IconData icon, String title, String subtitle, Color color) => _SettingTile(
          icon: icon,
          color: color,
          title: title,
          subtitle: subtitle,
          trailing: Switch(
            value: settings[key] ?? false,
            onChanged: (_) => ref.read(settingsProvider.notifier).toggle(key),
          ),
        );

    // Doctors: email + password account, no own sleep, no mattresses, no mode choice.
    final isDoctor = user.isDoctor;
    final displayName = isDoctor
        ? (user.name.isEmpty ? 'Doctor account' : 'Dr. ${user.name}')
        : user.name;
    void edit() => _editProfile(context, ref, user);
    return Scaffold(
      body: StarfieldBackground(
        showClouds: false,
        child: SafeArea(
          bottom: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 40),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                FadeSlideIn(
                  child: Row(
                    children: [
                      CircleIconButton(icon: Icons.arrow_back_rounded, onTap: () => context.pop()),
                      const SizedBox(width: 14),
                      Expanded(child: Text('Profile', style: AppText.display(22, weight: FontWeight.w700))),
                    ],
                  ),
                ),
                const SizedBox(height: 18),

                // ── Who you are: avatar, name, email, one clear Edit action
                FadeSlideIn(
                  delay: stagger(1),
                  child: GlassCard(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            _Avatar(initials: user.initials),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(displayName, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.display(20)),
                                  const SizedBox(height: 3),
                                  Text(user.email, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.body(13.5)),
                                  const SizedBox(height: 8),
                                  if (isDoctor)
                                    const ChipTag('Doctor account', color: AppColors.teal, icon: Icons.medical_services_rounded)
                                  else
                                    Builder(builder: (context) {
                                      final active = ref.watch(activeModeProvider);
                                      return ChipTag('${active.name} mode', color: active.colors.first, icon: active.icon);
                                    }),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        _SmallButton(icon: Icons.edit_rounded, label: 'Edit profile', onTap: edit),
                      ],
                    ),
                  ),
                ),

                if (!isDoctor) ...[
                  const SizedBox(height: 12),
                  FadeSlideIn(
                    delay: stagger(2),
                    child: Row(
                      children: [
                        Expanded(child: _Stat(label: 'Age', value: '${user.age}', unit: 'yrs')),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _Stat(
                            label: 'Height',
                            value: metric ? '${user.heightCm}' : (user.heightCm / 2.54).toStringAsFixed(0),
                            unit: metric ? 'cm' : 'in',
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _Stat(
                            label: 'Weight',
                            value: metric ? '${user.weightKg}' : (user.weightKg * 2.2046).toStringAsFixed(0),
                            unit: metric ? 'kg' : 'lb',
                          ),
                        ),
                      ],
                    ),
                  ),

                  // ── Personal details as readable rows instead of one grey line
                  const SectionHeader('Personal details'),
                  GlassCard(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Column(
                      children: [
                        _InfoRow(
                          icon: Icons.phone_rounded,
                          label: 'Phone',
                          value: user.phone.isEmpty ? 'Add your phone number' : _prettyPhone(user.phone, user.nationality),
                          onTap: edit,
                        ),
                        _InfoRow(
                          icon: Icons.flag_rounded,
                          label: 'Nationality',
                          value: user.nationality.isEmpty ? 'Not set' : user.nationality,
                          onTap: edit,
                        ),
                        _InfoRow(
                          icon: user.gender == Gender.female ? Icons.female_rounded : Icons.male_rounded,
                          label: 'Gender',
                          value: user.gender?.label ?? 'Not set',
                        ),
                        _InfoRow(
                          icon: Icons.cake_rounded,
                          label: 'Birth date',
                          value: user.birthDate == null ? 'Not set' : formatBirthDate(user.birthDate!),
                          onTap: edit,
                        ),
                      ],
                    ),
                  ),

                  const SectionHeader('Sleep mode'),
                  Builder(builder: (context) {
                    final active = ref.watch(activeModeProvider);
                    return GlassCard(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: _SettingTile(
                        icon: active.icon,
                        color: active.colors.first,
                        title: active.name,
                        subtitle: active.tagline,
                        trailing: Text('Change', style: AppText.body(13, color: AppColors.lavender, weight: FontWeight.w700)),
                        onTap: () => context.push('/modes/change'),
                      ),
                    );
                  }),

                  const SectionHeader('My mattresses'),
                  for (var i = 0; i < devices.length; i++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _DeviceCard(device: devices[i], onTap: () => _deviceSheet(context, ref, devices[i])),
                    ),
                  Pressable(
                    onTap: () => context.push('/pair'),
                    child: CustomPaint(
                      painter: _DashedBorder(),
                      child: SizedBox(
                        height: 58,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.add_circle_rounded, color: AppColors.lavender),
                            const SizedBox(width: 10),
                            Text(devices.isEmpty ? 'Pair your mattress' : 'Pair a new mattress',
                                style: AppText.body(14.5, color: AppColors.lavender, weight: FontWeight.w800)),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],

                const SectionHeader('Notifications'),
                GlassCard(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Column(children: isDoctor
                      ? [
                          toggle('guardian_alerts', Icons.shield_rounded, 'Patient alerts', 'When a patient\'s Guardian flags something', AppColors.coral),
                          toggle('weekly_summary', Icons.calendar_month_rounded, 'Weekly patient digest', 'Every Sunday', AppColors.sky),
                        ]
                      : [
                          toggle('guardian_alerts', Icons.shield_rounded, 'Guardian alerts', 'Unusual patterns during the night', AppColors.coral),
                          toggle('morning_report', Icons.wb_twilight_rounded, 'Morning report', 'Your sleep summary when you wake', AppColors.amber),
                          toggle('bedtime_reminder', Icons.alarm_rounded, 'Bedtime reminder', 'A gentle nudge to wind down', AppColors.lavender),
                          toggle('weekly_summary', Icons.calendar_month_rounded, 'Weekly summary', 'Trends every Sunday', AppColors.sky),
                        ]),
                ),

                if (!isDoctor) ...[
                  const SectionHeader('Privacy'),
                  GlassCard(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Column(children: [
                      toggle('share_doctor', Icons.medical_services_rounded, 'Share with my doctor', 'Doctor dashboard can view your reports', AppColors.teal),
                      toggle('improve_models', Icons.science_rounded, 'Help improve NUVIA', 'Use anonymised data to train models', AppColors.sky),
                      _SettingTile(
                        icon: Icons.download_rounded,
                        color: AppColors.mint,
                        title: 'Download my data',
                        subtitle: 'All sessions as a CSV file',
                        trailing: const Icon(Icons.chevron_right_rounded, color: AppColors.textLow),
                        // Opens the table preview; Save downloads it on web, shares it on phones.
                        onTap: () => showCsvSheet(
                          context,
                          fileName: csvFileName('all-sessions'),
                          csv: SleepCsv.summary(ref.read(historyProvider)),
                        ),
                      ),
                    ]),
                  ),
                ],

                const SectionHeader('Preferences'),
                GlassCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Language', style: AppText.label),
                      const SizedBox(height: 10),
                      SegmentedPill(
                        options: const ['English', 'العربية'],
                        index: lang,
                        onChanged: (i) => ref.read(languageProvider.notifier).state = i,
                      ),
                      const SizedBox(height: 18),
                      Text('Units', style: AppText.label),
                      const SizedBox(height: 10),
                      SegmentedPill(
                        options: const ['Metric', 'Imperial'],
                        index: metric ? 0 : 1,
                        onChanged: (i) {
                          if ((i == 0) != metric) ref.read(settingsProvider.notifier).toggle('metric_units');
                        },
                      ),
                    ],
                  ),
                ),

                // ── Account actions, kept apart from everyday settings
                const SizedBox(height: 28),
                OutlineButtonX(
                  label: 'Log out',
                  icon: Icons.logout_rounded,
                  color: AppColors.coral,
                  onPressed: () {
                    ref.read(authServiceProvider).logout();
                    context.go('/login');
                  },
                ),
                const SizedBox(height: 6),
                Center(
                  child: TextButton.icon(
                    onPressed: () => _confirmDelete(context, ref),
                    icon: const Icon(Icons.delete_forever_rounded, size: 18, color: AppColors.textLow),
                    label: Text(
                      isDoctor ? 'Delete doctor account' : 'Delete account',
                      style: AppText.body(13, color: AppColors.textLow, weight: FontWeight.w700),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Center(child: Text('NUVIA 0.6.0 · Not a medical device', style: AppText.body(12, color: AppColors.textLow))),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// "+20101234567" -> "+20 101234567" for display.
  static String _prettyPhone(String stored, String nationality) {
    final code = dialCodeFor(nationality);
    if (code == null) return stored;
    return '$code ${localPhone(stored, nationality)}';
  }

  void _editProfile(BuildContext context, WidgetRef ref, UserProfile user) {
    final first = TextEditingController(text: user.firstName);
    final last = TextEditingController(text: user.lastName);
    final nationality = TextEditingController(text: user.nationality);
    final phone = TextEditingController(text: localPhone(user.phone, user.nationality)); // digits only
    final birth = TextEditingController(text: user.birthDate == null ? '' : formatBirthDate(user.birthDate!));
    DateTime? birthDate = user.birthDate;
    var height = user.heightCm.toDouble();
    var weight = user.weightKg.toDouble();
    final isDoctor = user.isDoctor; // doctors: optional name only
    String? formError;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => _Sheet(
          title: 'Edit profile',
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * 0.6),
            child: SingleChildScrollView(
              child: Column(
                children: [
                  NuviaTextField(
                    controller: first,
                    label: 'First name',
                    icon: Icons.person_rounded,
                    textCapitalization: TextCapitalization.words,
                    textInputAction: TextInputAction.next,
                  ),
                  const SizedBox(height: 14),
                  NuviaTextField(
                    controller: last,
                    label: 'Last name',
                    icon: Icons.person_outline_rounded,
                    textCapitalization: TextCapitalization.words,
                    textInputAction: TextInputAction.next,
                  ),
                  const SizedBox(height: 14),
                  if (!isDoctor) ...[
                  NuviaTextField(
                    controller: nationality,
                    label: 'Nationality',
                    icon: Icons.flag_rounded,
                    readOnly: true,
                    trailing: const Icon(Icons.arrow_drop_down_rounded, color: AppColors.textLow),
                    onTap: () async {
                      final picked = await showNationalityPicker(
                        ctx,
                        selected: nationality.text.isEmpty ? null : nationality.text,
                      );
                      if (picked != null) setSheet(() => nationality.text = picked); // updates the +code prefix
                    },
                  ),
                  const SizedBox(height: 14),
                  NuviaTextField(
                    controller: phone,
                    label: 'Phone number',
                    icon: Icons.phone_rounded,
                    keyboardType: TextInputType.number,
                    textDirection: TextDirection.ltr,
                    prefixText: dialPrefixFor(nationality.text),
                    hint: '${phoneDigitsAfterCode(dialCodeFor(nationality.text))} numbers',
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly, // numbers only
                      LengthLimitingTextInputFormatter(phoneDigitsAfterCode(dialCodeFor(nationality.text))),
                    ],
                  ),
                  const SizedBox(height: 14),
                  NuviaTextField(
                    controller: birth,
                    label: 'Birth date',
                    icon: Icons.cake_rounded,
                    readOnly: true,
                    trailing: const Icon(Icons.calendar_month_rounded, color: AppColors.textLow),
                    onTap: () async {
                      final picked = await showBirthDatePicker(ctx, selected: birthDate);
                      if (picked != null) {
                        birthDate = picked;
                        birth.text = formatBirthDate(picked);
                      }
                    },
                  ),
                  const SizedBox(height: 14),
                  _SliderRow(label: 'Height', value: height, min: 80, max: 220, unit: 'cm', onChanged: (v) => setSheet(() => height = v)),
                  _SliderRow(label: 'Weight', value: weight, min: 15, max: 200, unit: 'kg', onChanged: (v) => setSheet(() => weight = v)),
                  ],
                  if (formError != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(formError!, style: AppText.body(12.5, color: AppColors.coral)),
                    ),
                  const SizedBox(height: 16),
                  GradientButton(
                    label: 'Save',
                    onPressed: () {
                      if (isDoctor) {
                        // Name is optional for doctors, but must be valid if typed.
                        String? opt(String v, String label) => v.trim().isEmpty ? null : validateName(v, label: label);
                        final error = opt(first.text, 'first name') ?? opt(last.text, 'last name');
                        if (error != null) {
                          setSheet(() => formError = error);
                          return;
                        }
                        ref.read(authServiceProvider).updateProfile(user.copyWith(
                              firstName: first.text.trim(),
                              lastName: last.text.trim(),
                            ));
                        Navigator.pop(ctx);
                        showNuviaSnack(context, 'Profile updated');
                        return;
                      }
                      final error = validateName(first.text, label: 'first name') ??
                          validateName(last.text, label: 'last name') ??
                          validateRequired(nationality.text, 'Please select your nationality') ??
                          validatePhoneDigits(phone.text, dialCode: dialCodeFor(nationality.text)) ??
                          validateBirthDate(birthDate);
                      if (error != null) {
                        setSheet(() => formError = error);
                        return;
                      }
                      ref.read(authServiceProvider).updateProfile(user.copyWith(
                            firstName: first.text.trim(),
                            lastName: last.text.trim(),
                            nationality: nationality.text.trim(),
                            phone: buildPhone(phone.text, nationality.text.trim()),
                            birthDate: birthDate,
                            heightCm: height.round(),
                            weightKg: weight.round(),
                          ));
                      Navigator.pop(ctx);
                      showNuviaSnack(context, 'Profile updated');
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _deviceSheet(BuildContext context, WidgetRef ref, PairedDevice d) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        Widget action(IconData i, String t, Color c, VoidCallback onTap) => _SettingTile(
              icon: i,
              color: c,
              title: t,
              trailing: const Icon(Icons.chevron_right_rounded, color: AppColors.textLow),
              onTap: onTap,
            );
        return _Sheet(
          title: d.name,
          child: Column(
            children: [
              action(Icons.fact_check_rounded, 'Run sensor self-test', AppColors.mint, () {
                Navigator.pop(ctx);
                context.push(Uri(path: '/pair', queryParameters: {'serial': d.serial}).toString());
              }),
              action(Icons.restart_alt_rounded, 'Restart sensors', AppColors.sky, () {
                Navigator.pop(ctx);
                showNuviaSnack(context, 'Sensors restarting…');
              }),
              action(Icons.tune_rounded, 'Recalibrate body pressure baseline', AppColors.fsr, () {
                Navigator.pop(ctx);
                showNuviaSnack(context, 'Lie still for 10 seconds to recalibrate');
              }),
              action(Icons.wifi_rounded, 'Wi-Fi settings', AppColors.lavender, () {
                Navigator.pop(ctx);
                context.push(Uri(path: '/pair', queryParameters: {'serial': d.serial}).toString());
              }),
              action(Icons.link_off_rounded, 'Unpair this mattress', AppColors.coral, () {
                ref.read(devicesProvider.notifier).state =
                    ref.read(devicesProvider).where((x) => x.id != d.id).toList();
                Navigator.pop(ctx);
                showNuviaSnack(context, '${d.name} unpaired', icon: Icons.link_off_rounded);
              }),
            ],
          ),
        );
      },
    );
  }

  void _confirmDelete(BuildContext context, WidgetRef ref) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surfaceHi,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text('Delete account?', style: AppText.display(20)),
        content: Text(
          'This permanently removes your profile, devices and all sleep history. This can\'t be undone.',
          style: AppText.body(14, height: 1.5),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text('Cancel', style: AppText.body(14, weight: FontWeight.w700))),
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              ref.read(authServiceProvider).deleteAccount();
              context.go('/login');
            },
            child: Text('Delete', style: AppText.body(14, color: AppColors.coral, weight: FontWeight.w800)),
          ),
        ],
      ),
    );
  }
}

/// Initials in a soft gradient ring. Static: the old ring spun forever.
class _Avatar extends StatelessWidget {
  const _Avatar({required this.initials});
  final String initials;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 76,
      height: 76,
      padding: const EdgeInsets.all(3),
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        gradient: SweepGradient(colors: [AppColors.violet, AppColors.teal, AppColors.lavender, AppColors.violet]),
      ),
      child: Container(
        alignment: Alignment.center,
        decoration: const BoxDecoration(shape: BoxShape.circle, color: AppColors.surfaceHi),
        child: Text(initials, style: AppText.display(26, weight: FontWeight.w600)),
      ),
    );
  }
}

class _SmallButton extends StatelessWidget {
  const _SmallButton({required this.icon, required this.label, required this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      child: Container(
        height: 42,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          color: Colors.white.withValues(alpha: 0.08),
          border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 17, color: AppColors.lavender),
            const SizedBox(width: 8),
            Text(label, style: AppText.body(14, color: AppColors.textHi, weight: FontWeight.w700)),
          ],
        ),
      ),
    );
  }
}

/// One personal detail: icon, label on the left, value on the right.
class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.icon, required this.label, required this.value, this.onTap});
  final IconData icon;
  final String label, value;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final row = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          Icon(icon, size: 19, color: AppColors.textLow),
          const SizedBox(width: 12),
          Text(label, style: AppText.body(14, color: AppColors.textMid)),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textDirection: label == 'Phone' ? TextDirection.ltr : null,
              style: AppText.body(14, color: AppColors.textHi, weight: FontWeight.w700),
            ),
          ),
          if (onTap != null) ...[
            const SizedBox(width: 6),
            const Icon(Icons.chevron_right_rounded, size: 18, color: AppColors.textLow),
          ],
        ],
      ),
    );
    return onTap == null ? row : Pressable(onTap: onTap, scale: 0.98, child: row);
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value, required this.unit});
  final String label, value, unit;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      padding: const EdgeInsets.symmetric(vertical: 14),
      radius: 20,
      child: Column(
        children: [
          Text(label.toUpperCase(), style: AppText.label),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(value, style: AppText.display(22)),
              const SizedBox(width: 3),
              Text(unit, style: AppText.body(12, color: AppColors.textLow)),
            ],
          ),
        ],
      ),
    );
  }
}

class _DeviceCard extends StatelessWidget {
  const _DeviceCard({required this.device, required this.onTap});
  final PairedDevice device;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final status = device.online ? AppColors.mint : AppColors.coral;
    return GlassCard(
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), gradient: AppColors.aurora),
            child: const Icon(Icons.bed_rounded, color: Colors.white, size: 26),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(device.name, style: AppText.body(15, color: AppColors.textHi, weight: FontWeight.w800)),
                const SizedBox(height: 2),
                Text('${device.serial} · ${kSensors.length} sensors', style: AppText.body(12.5)),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Container(width: 8, height: 8, decoration: BoxDecoration(shape: BoxShape.circle, color: status)),
                    const SizedBox(width: 6),
                    Text(device.online ? 'Online' : 'Offline', style: AppText.body(12.5, color: status, weight: FontWeight.w700)),
                    if (device.online) ...[
                      const SizedBox(width: 10),
                      _SignalBars(strength: device.signal),
                    ],
                  ],
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right_rounded, color: AppColors.textLow),
        ],
      ),
    );
  }
}

/// Four little bars, filled by Wi-Fi signal strength (0–1).
class _SignalBars extends StatelessWidget {
  const _SignalBars({required this.strength});
  final double strength;

  @override
  Widget build(BuildContext context) {
    final lit = (strength * 4).ceil().clamp(1, 4);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        for (var i = 0; i < 4; i++)
          Container(
            width: 3.5,
            height: 5.0 + i * 3,
            margin: const EdgeInsets.only(right: 2),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(2),
              color: i < lit ? AppColors.mint : Colors.white.withValues(alpha: 0.2),
            ),
          ),
      ],
    );
  }
}

class _SettingTile extends StatelessWidget {
  const _SettingTile({
    required this.icon,
    required this.color,
    required this.title,
    this.subtitle,
    this.trailing,
    this.onTap,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final row = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        children: [
          IconBubble(icon, color: color, size: 38),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: AppText.body(14.5, color: AppColors.textHi, weight: FontWeight.w700)),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(subtitle!, style: AppText.body(12.5)),
                ],
              ],
            ),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
    return onTap == null ? row : Pressable(onTap: onTap, scale: 0.98, child: row);
  }
}

class _SliderRow extends StatelessWidget {
  const _SliderRow({
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.unit,
    required this.onChanged,
  });
  final String label;
  final double value, min, max;
  final String unit;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(width: 64, child: Text(label, style: AppText.body(14, color: AppColors.textHi, weight: FontWeight.w700))),
        Expanded(child: Slider(value: value, min: min, max: max, onChanged: onChanged)),
        SizedBox(
          width: 64,
          child: Text('${value.round()} $unit', textAlign: TextAlign.right, style: AppText.body(13, weight: FontWeight.w700)),
        ),
      ],
    );
  }
}

/// Shared glass bottom sheet.
class _Sheet extends StatelessWidget {
  const _Sheet({required this.title, required this.child});
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Container(
        margin: const EdgeInsets.all(10),
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(30),
          border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
        ),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(4)),
              ),
              const SizedBox(height: 16),
              Text(title, style: AppText.display(19)),
              const SizedBox(height: 16),
              // Scrolls instead of overflowing on short screens / small windows.
              Flexible(child: SingleChildScrollView(child: child)),
            ],
          ),
        ),
      ),
    );
  }
}

class _DashedBorder extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final rrect = RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(22));
    final path = Path()..addRRect(rrect);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..color = AppColors.lavender.withValues(alpha: 0.5);
    for (final metric in path.computeMetrics()) {
      double d = 0;
      while (d < metric.length) {
        final len = math.min(8.0, metric.length - d);
        canvas.drawPath(metric.extractPath(d, d + len), paint);
        d += 14;
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
