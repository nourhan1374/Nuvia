import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/glass_card.dart';
import '../../core/widgets/starfield_background.dart';
import '../user_management/auth_service.dart';
import 'doctor_data.dart';
import 'doctor_widgets.dart';

/// Practice details of the signed-in doctor (front-end demo values).
class DoctorPracticeInfo {
  const DoctorPracticeInfo({
    this.specialty = 'Sleep medicine',
    this.clinic = 'NUVIA Sleep Clinic, Cairo',
    this.licence = 'EG-MD-48213',
    this.hours = 'Sun–Thu · 09:00–17:00',
  });

  final String specialty;
  final String clinic;
  final String licence;
  final String hours;
}

final doctorPracticeProvider = StateProvider<DoctorPracticeInfo>((ref) => const DoctorPracticeInfo());

/// Doctor notification preferences.
final doctorPrefsProvider = StateProvider<Map<String, bool>>(
  (ref) => const {'critical': true, 'brief': true, 'messages': true, 'quiet': false},
);

/// The doctor's own profile. Unlike the patient profile it has no sleep
/// tracking, mattress pairing or sleep modes: the doctor is not tracked.
class DoctorProfileScreen extends ConsumerWidget {
  const DoctorProfileScreen({super.key});

  static const _prefs = [
    ('critical', 'Critical alerts', 'Notify me as soon as one is raised', Icons.error_rounded, AppColors.coral),
    ('brief', 'Morning brief', 'Daily practice summary at 08:00', Icons.wb_sunny_rounded, AppColors.amber),
    ('messages', 'Patient messages', 'Notify me about new messages', Icons.forum_rounded, AppColors.sky),
    (
      'quiet',
      'Quiet hours',
      'Mute everything except critical alerts, 22:00–07:00',
      Icons.do_not_disturb_on_rounded,
      AppColors.lavender,
    ),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(userProvider);
    final info = ref.watch(doctorPracticeProvider);
    final prefs = ref.watch(doctorPrefsProvider);
    final lang = ref.watch(languageProvider);
    final name = '${user.firstName} ${user.lastName}'.trim();
    final initials = [
      for (final s in name.split(' '))
        if (s.isNotEmpty) s[0].toUpperCase(),
    ].take(2).join();
    final shared = DoctorData.patients.where((p) => p.consented).length;
    final pending = DoctorData.patients.length - shared;
    void back() => context.canPop() ? context.pop() : context.go('/doctor');

    return StarfieldBackground(
      showClouds: false,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 30),
            children: [
              Row(
                children: [
                  CircleIconButton(icon: Icons.arrow_back_rounded, onTap: back),
                  const SizedBox(width: 12),
                  Expanded(child: Text('Doctor profile', style: AppText.display(22))),
                  CircleIconButton(icon: Icons.edit_rounded, onTap: () => _edit(context)),
                ],
              ),
              const SizedBox(height: 18),

              // Identity
              GlassCard(
                glow: AppColors.teal,
                child: Row(
                  children: [
                    Container(
                      width: 64,
                      height: 64,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(20),
                        gradient: const LinearGradient(colors: [Color(0xFF14B8A6), Color(0xFF3B82F6)]),
                      ),
                      child: Text(initials.isEmpty ? 'Dr' : initials,
                          style: AppText.display(22, color: Colors.white)),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            name.isEmpty ? 'Doctor' : 'Dr. $name',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppText.display(19),
                          ),
                          Text(info.specialty,
                              style: AppText.body(13, color: AppColors.teal, weight: FontWeight.w600)),
                          Text(
                            user.email.isEmpty ? info.clinic : user.email,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppText.body(12, color: AppColors.textLow),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: KpiTile(
                      label: 'Sharing with you',
                      value: shared.toDouble(),
                      icon: Icons.groups_rounded,
                      color: AppColors.sky,
                      caption: 'Active patients',
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: KpiTile(
                      label: 'Awaiting consent',
                      value: pending.toDouble(),
                      icon: Icons.hourglass_top_rounded,
                      color: AppColors.amber,
                      caption: 'Invitations sent',
                    ),
                  ),
                ],
              ),

              // Practice
              const SectionHeader('Practice'),
              GlassCard(
                child: Column(
                  children: [
                    InfoRow('Specialty', info.specialty),
                    InfoRow('Clinic', info.clinic),
                    InfoRow('Licence no.', info.licence),
                    InfoRow('Working hours', info.hours),
                  ],
                ),
              ),

              // Notifications
              const SectionHeader('Notifications'),
              GlassCard(
                padding: const EdgeInsets.fromLTRB(16, 8, 10, 8),
                child: Column(
                  children: [
                    for (final pr in _prefs)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Row(
                          children: [
                            IconBubble(pr.$4, color: pr.$5, size: 36),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(pr.$2,
                                      style: AppText.body(14, color: AppColors.textHi, weight: FontWeight.w700)),
                                  Text(pr.$3, style: AppText.body(11.5, color: AppColors.textLow)),
                                ],
                              ),
                            ),
                            Switch(
                              value: prefs[pr.$1] ?? false,
                              onChanged: (v) => ref.read(doctorPrefsProvider.notifier).update((m) => {...m, pr.$1: v}),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),

              // Language
              const SectionHeader('Language'),
              SegmentedPill(
                options: const ['English', 'العربية'],
                index: lang,
                onChanged: (i) => ref.read(languageProvider.notifier).state = i,
              ),

              // Privacy
              const SectionHeader('Privacy'),
              GlassCard(
                child: Row(
                  children: [
                    const IconBubble(Icons.verified_user_rounded, color: AppColors.mint, size: 36),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Patients decide what they share and can stop at any time. '
                        'You only see data they have consented to.',
                        style: AppText.body(12.5),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 26),
              OutlineButtonX(
                label: 'Log out',
                icon: Icons.logout_rounded,
                color: AppColors.coral,
                onPressed: () {
                  ref.read(authServiceProvider).logout();
                  context.go('/login');
                },
              ),
              const SizedBox(height: 18),
              Center(
                child: Text('NUVIA 0.6.0 · Doctor workspace · Not a medical device',
                    style: AppText.body(12, color: AppColors.textLow)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _edit(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.bgTop,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (_) => const _DoctorEditSheet(),
    );
  }
}

class _DoctorEditSheet extends ConsumerStatefulWidget {
  const _DoctorEditSheet();

  @override
  ConsumerState<_DoctorEditSheet> createState() => _DoctorEditSheetState();
}

class _DoctorEditSheetState extends ConsumerState<_DoctorEditSheet> {
  late final DoctorPracticeInfo _info = ref.read(doctorPracticeProvider);
  late final _specialty = TextEditingController(text: _info.specialty);
  late final _clinic = TextEditingController(text: _info.clinic);
  late final _licence = TextEditingController(text: _info.licence);
  late final _hours = TextEditingController(text: _info.hours);

  @override
  void dispose() {
    _specialty.dispose();
    _clinic.dispose();
    _licence.dispose();
    _hours.dispose();
    super.dispose();
  }

  void _save() {
    String pick(TextEditingController c, String fallback) => c.text.trim().isEmpty ? fallback : c.text.trim();
    ref.read(doctorPracticeProvider.notifier).state = DoctorPracticeInfo(
      specialty: pick(_specialty, _info.specialty),
      clinic: pick(_clinic, _info.clinic),
      licence: pick(_licence, _info.licence),
      hours: pick(_hours, _info.hours),
    );
    showNuviaSnack(context, 'Practice details saved', icon: Icons.check_rounded);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(22, 14, 22, MediaQuery.viewInsetsOf(context).bottom + 22),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(2)),
            ),
          ),
          const SizedBox(height: 18),
          Text('Edit practice details', style: AppText.display(20)),
          const SizedBox(height: 16),
          NuviaTextField(controller: _specialty, label: 'Specialty', icon: Icons.medical_services_rounded),
          const SizedBox(height: 12),
          NuviaTextField(controller: _clinic, label: 'Clinic', icon: Icons.local_hospital_rounded),
          const SizedBox(height: 12),
          NuviaTextField(controller: _licence, label: 'Licence number', icon: Icons.badge_rounded),
          const SizedBox(height: 12),
          NuviaTextField(controller: _hours, label: 'Working hours', icon: Icons.schedule_rounded),
          const SizedBox(height: 18),
          GradientButton(label: 'Save', icon: Icons.check_rounded, onPressed: _save),
        ],
      ),
    );
  }
}
