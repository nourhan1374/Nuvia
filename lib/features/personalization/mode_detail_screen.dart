import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/providers.dart';
import '../../core/models/sleep_mode.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/glass_card.dart';
import '../../core/widgets/motion.dart';
import '../doctor/doctor_data.dart';
import '../doctor/doctor_widgets.dart';
import 'state/personalization_models.dart';
import 'state/personalization_providers.dart';
import 'widgets/care_contacts_card.dart';
import 'widgets/schedule_editor.dart';

/// Preview and configure one mode: what changes, goal, schedule, the mode's
/// own settings and (for care modes) who is linked. Nothing is applied until
/// the user taps Activate / Save.
class ModeDetailScreen extends ConsumerStatefulWidget {
  const ModeDetailScreen({super.key, required this.modeId});
  final String modeId;

  @override
  ConsumerState<ModeDetailScreen> createState() => _ModeDetailScreenState();
}

class _ModeDetailScreenState extends ConsumerState<ModeDetailScreen> {
  late final SleepMode _mode;
  late double _goal;
  late SleepSchedule _schedule;
  late Map<String, bool> _settings;
  bool _saving = false;

  bool get _isDoctor => _mode.id == 'doctor';

  @override
  void initState() {
    super.initState();
    _mode = modeById(ref.read(modesProvider), widget.modeId);
    final prefs = ref.read(modePreferencesProvider.notifier).of(_mode);
    final isActive = ref.read(activeModeIdProvider) == _mode.id;
    // The active goal can also be changed elsewhere (e.g. Profile), so it wins.
    _goal = isActive ? ref.read(sleepGoalProvider) : prefs.goalHours;
    _schedule = ref.read(scheduleProvider);
    _settings = Map.of(prefs.settings);
  }

  ModePreferences get _prefs => ModePreferences(goalHours: _goal, settings: Map.unmodifiable(_settings));

  void _resetDefaults() {
    final d = ModePreferences.defaultsFor(_mode);
    setState(() {
      _goal = d.goalHours;
      _settings = Map.of(d.settings);
    });
    showNuviaSnack(context, 'Defaults restored — tap Save to keep them', icon: Icons.restart_alt_rounded);
  }

  Future<void> _activate() async {
    if (_saving) return; // ignore repeated taps while saving
    final wasActive = ref.read(activeModeIdProvider) == _mode.id;
    setState(() => _saving = true);
    // Stand-in for the backend call that will store the preferences.
    await Future<void>.delayed(const Duration(milliseconds: 700));
    if (!mounted) return;

    final ok = ref.read(personalizationControllerProvider).activate(_mode, prefs: _prefs, schedule: _schedule);
    setState(() => _saving = false);
    if (!ok) {
      showNuviaSnack(context, "${_mode.name} mode isn't available for this account", icon: Icons.error_rounded);
      return;
    }

    if (wasActive) {
      showNuviaSnack(context, '${_mode.name} settings saved');
      if (context.canPop()) context.pop();
      return;
    }
    if (_isDoctor) {
      // Doctor mode has its own dashboard instead of the patient tabs.
      context.go('/doctor');
      return;
    }
    showNuviaSnack(context, '${_mode.name} mode is on — welcome to your space');
    if (_mode.id == 'standard') {
      if (context.canPop()) context.pop();
    } else {
      context.go('/hub/${_mode.id}'); // every mode opens its own space
    }
  }

  @override
  Widget build(BuildContext context) {
    final isActive = ref.watch(activeModeIdProvider) == _mode.id;
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return Scaffold(
      backgroundColor: AppColors.bg,
      body: Stack(
        children: [
          CustomScrollView(
            slivers: [
              SliverToBoxAdapter(child: _header(context, isActive)),
              SliverPadding(
                padding: EdgeInsets.fromLTRB(20, 8, 20, bottomInset + 100),
                sliver: SliverList(
                  delegate: SliverChildListDelegate([
                    FadeSlideIn(
                      delay: stagger(1),
                      child: Text(_mode.description, style: AppText.body(14.5, height: 1.55)),
                    ),
                    const SectionHeader('What changes in this mode'),
                    for (var i = 0; i < _mode.features.length; i++)
                      FadeSlideIn(
                        delay: stagger(2 + i),
                        offset: const Offset(0.1, 0),
                        child: _FeatureRow(text: _mode.features[i], gradient: _mode.gradient),
                      ),
                    const SectionHeader('Personal goal'),
                    _GoalCard(
                      goal: _goal,
                      color: _mode.colors.first,
                      onChanged: (v) => setState(() => _goal = v),
                    ),
                    const SectionHeader('Schedule'),
                    ScheduleEditor(
                      schedule: _schedule,
                      goalHours: _goal,
                      accent: _mode.colors.first,
                      onChanged: (s) => setState(() => _schedule = s),
                    ),
                    if (_mode.settings.isNotEmpty) ...[
                      SectionHeader('Mode settings', action: 'Reset', onAction: _resetDefaults),
                      GlassCard(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                        child: Column(
                          children: [
                            for (final key in _mode.settings)
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(key,
                                        style: AppText.body(14, color: AppColors.textHi, weight: FontWeight.w600)),
                                  ),
                                  Switch(
                                    value: _settings[key] ?? false,
                                    onChanged: (v) => setState(() => _settings[key] = v),
                                  ),
                                ],
                              ),
                          ],
                        ),
                      ),
                    ],
                    if (!_isDoctor) ...[
                      const SizedBox(height: 14),
                      OutlineButtonX(
                        label: 'Preview your ${_mode.name} space',
                        icon: Icons.auto_awesome_rounded,
                        color: _mode.colors.first,
                        onPressed: () => context.push('/hub/${_mode.id}'),
                      ),
                    ],
                    if (_isDoctor) ...[
                      const SectionHeader('Patient histories'),
                      for (var i = 0; i < DoctorData.patients.length; i++)
                        FadeSlideIn(
                          delay: stagger(i),
                          offset: const Offset(0.08, 0),
                          child: Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: PatientRowTile(patient: DoctorData.patients[i]),
                          ),
                        ),
                      const SizedBox(height: 4),
                      OutlineButtonX(
                        label: 'Open doctor dashboard',
                        icon: Icons.dashboard_rounded,
                        color: _mode.colors.first,
                        onPressed: () => context.go('/doctor'),
                      ),
                    ] else if (_mode.hasDependents) ...[
                      const SectionHeader('People & permissions'),
                      CareContactsCard(mode: _mode),
                    ],
                    if (_mode.id == 'baby') ...[
                      const SizedBox(height: 14),
                      _SafetyNote(color: _mode.colors.first),
                    ],
                  ]),
                ),
              ),
            ],
          ),
          Positioned(
            left: 20,
            right: 20,
            bottom: bottomInset + 8,
            child: GradientButton(
              label: isActive ? 'Save changes' : 'Activate ${_mode.name}',
              icon: isActive ? Icons.check_rounded : Icons.bolt_rounded,
              gradient: _mode.gradient,
              loading: _saving,
              onPressed: _activate,
            ),
          ),
        ],
      ),
    );
  }

  Widget _header(BuildContext context, bool isActive) {
    return Container(
      height: 300,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [_mode.colors.first.withValues(alpha: 0.55), _mode.colors.last.withValues(alpha: 0.15), AppColors.bg],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
      ),
      child: SafeArea(
        bottom: false,
        child: Stack(
          children: [
            Positioned(
              left: 16,
              top: 8,
              child: CircleIconButton(
                icon: Icons.arrow_back_rounded,
                onTap: () => context.canPop() ? context.pop() : context.go('/modes'),
              ),
            ),
            if (isActive)
              const Positioned(
                right: 16,
                top: 16,
                child: ChipTag('Active', color: AppColors.mint, icon: Icons.check_circle_rounded),
              ),
            Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SizedBox(height: 8),
                  RippleRings(
                    size: 140,
                    color: Colors.white,
                    child: Hero(
                      tag: 'mode-icon-${_mode.id}',
                      child: Container(
                        width: 84,
                        height: 84,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: _mode.gradient,
                          boxShadow: [BoxShadow(color: _mode.colors.first.withValues(alpha: 0.6), blurRadius: 36)],
                        ),
                        child: Icon(_mode.icon, color: Colors.white, size: 46),
                      ),
                    ),
                  ),
                  Text(_mode.name, style: AppText.display(28)),
                  const SizedBox(height: 4),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 32),
                    child: Text(_mode.tagline,
                        textAlign: TextAlign.center, style: AppText.body(14, color: Colors.white70)),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FeatureRow extends StatelessWidget {
  const _FeatureRow({required this.text, required this.gradient});
  final String text;
  final Gradient gradient;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(shape: BoxShape.circle, gradient: gradient),
            child: const Icon(Icons.check_rounded, color: Colors.white, size: 16),
          ),
          const SizedBox(width: 12),
          Expanded(child: Text(text, style: AppText.body(14.5, color: AppColors.textHi, weight: FontWeight.w700))),
        ],
      ),
    );
  }
}

class _GoalCard extends StatelessWidget {
  const _GoalCard({required this.goal, required this.color, required this.onChanged});
  final double goal;
  final Color color;
  final ValueChanged<double> onChanged;

  static const _min = 5.0;
  static const _max = 10.0;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              AnimatedNumber(
                value: goal,
                decimals: 1,
                duration: const Duration(milliseconds: 300),
                style: AppText.display(40, weight: FontWeight.w500),
              ),
              const SizedBox(width: 6),
              Text('hours of sleep', style: AppText.body(14)),
            ],
          ),
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              activeTrackColor: color,
              thumbColor: Colors.white,
              inactiveTrackColor: Colors.white.withValues(alpha: 0.1),
              overlayColor: color.withValues(alpha: 0.2),
              trackHeight: 6,
            ),
            child: Slider(
              value: goal.clamp(_min, _max).toDouble(),
              min: _min,
              max: _max,
              divisions: 10,
              label: '${goal.toStringAsFixed(1)} h',
              onChanged: onChanged,
            ),
          ),
          Row(
            children: [
              Text('5h', style: AppText.body(11, color: AppColors.textLow)),
              const Spacer(),
              Text('Most adults need 7–9h', style: AppText.body(11, color: AppColors.textLow)),
              const Spacer(),
              Text('10h', style: AppText.body(11, color: AppColors.textLow)),
            ],
          ),
        ],
      ),
    );
  }
}

/// Baby & Parent: NUVIA is not an infant monitor (see project boundaries).
class _SafetyNote extends StatelessWidget {
  const _SafetyNote({required this.color});
  final Color color;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      borderColor: color.withValues(alpha: 0.4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.health_and_safety_rounded, color: color, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'NUVIA does not monitor infants and never replaces safe-sleep guidance. '
              'Babies should sleep on their back on a firm, flat surface with no pillows or toppers.',
              style: AppText.body(12.5, color: AppColors.textHi, height: 1.5),
            ),
          ),
        ],
      ),
    );
  }
}
