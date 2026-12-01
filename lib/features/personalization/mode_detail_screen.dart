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

class ModeDetailScreen extends ConsumerStatefulWidget {
  const ModeDetailScreen({super.key, required this.modeId});
  final String modeId;

  @override
  ConsumerState<ModeDetailScreen> createState() => _ModeDetailScreenState();
}

class _ModeDetailScreenState extends ConsumerState<ModeDetailScreen> {
  late SleepMode _mode;
  late double _goal;
  late TimeOfDay _bed;
  late TimeOfDay _wake;
  late Map<String, bool> _settings;
  bool _saving = false;

  List<(String, String, bool)> get _dependents => _mode.id == 'doctor'
      ? [
          ('Patient A', 'Sleep reports · Alerts', true),
          ('Patient B', 'Reports only', false),
        ]
      : [
          ('Mom', 'Bed-exit · Vitals', true),
          ('Grandpa', 'Alerts only', false),
        ];

  @override
  void initState() {
    super.initState();
    _mode = ref.read(modesProvider).firstWhere((m) => m.id == widget.modeId, orElse: () => ref.read(modesProvider).first);
    final isActive = ref.read(activeModeIdProvider) == _mode.id;
    _goal = isActive ? ref.read(sleepGoalProvider) : _mode.defaultGoalHours;
    final s = ref.read(scheduleProvider);
    _bed = s.bedtime;
    _wake = s.wake;
    _settings = {for (var i = 0; i < _mode.settings.length; i++) _mode.settings[i]: i == 0};
  }

  Future<void> _pickTime(bool bed) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: bed ? _bed : _wake,
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: ColorScheme.dark(
            primary: _mode.colors.first,
            surface: AppColors.surfaceHi,
            onSurface: AppColors.textHi,
          ),
        ),
        child: child!,
      ),
    );
    if (picked == null) return;
    setState(() {
      if (bed) {
        _bed = picked;
      } else {
        _wake = picked;
      }
    });
  }

  Future<void> _activate() async {
    setState(() => _saving = true);
    await Future<void>.delayed(const Duration(milliseconds: 900));
    if (!mounted) return;
    ref.read(activeModeIdProvider.notifier).state = _mode.id;
    ref.read(sleepGoalProvider.notifier).state = _goal;
    ref.read(scheduleProvider.notifier).state = SleepSchedule(_bed, _wake);
    if (_mode.id == 'doctor') {
      // Doctor mode has its own dashboard instead of the patient tabs.
      context.go('/doctor');
      return;
    }
    showNuviaSnack(context, '${_mode.name} mode is on — welcome to your space');
    if (_mode.id == 'standard') {
      context.pop();
    } else {
      context.go('/hub/${_mode.id}'); // every mode opens its own space
    }
  }

  double get _hoursInBed {
    final b = _bed.hour * 60 + _bed.minute;
    var w = _wake.hour * 60 + _wake.minute;
    if (w <= b) w += 24 * 60;
    return (w - b) / 60;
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
              SliverToBoxAdapter(child: _header(context)),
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
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Row(
                            children: [
                              Container(
                                width: 28,
                                height: 28,
                                decoration: BoxDecoration(shape: BoxShape.circle, gradient: _mode.gradient),
                                child: const Icon(Icons.check_rounded, color: Colors.white, size: 16),
                              ),
                              const SizedBox(width: 12),
                              Text(_mode.features[i], style: AppText.body(14.5, color: AppColors.textHi, weight: FontWeight.w700)),
                            ],
                          ),
                        ),
                      ),
                    const SectionHeader('Personal goal'),
                    GlassCard(
                      child: Column(
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.baseline,
                            textBaseline: TextBaseline.alphabetic,
                            children: [
                              AnimatedNumber(
                                value: _goal,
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
                              activeTrackColor: _mode.colors.first,
                              thumbColor: Colors.white,
                              inactiveTrackColor: Colors.white.withValues(alpha: 0.1),
                              overlayColor: _mode.colors.first.withValues(alpha: 0.2),
                              trackHeight: 6,
                            ),
                            child: Slider(
                              value: _goal,
                              min: 5,
                              max: 10,
                              divisions: 10,
                              onChanged: (v) => setState(() => _goal = v),
                            ),
                          ),
                          Row(
                            children: [
                              Text('5h', style: AppText.body(11, color: AppColors.textLow)),
                              const Spacer(),
                              Text('10h', style: AppText.body(11, color: AppColors.textLow)),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SectionHeader('Schedule'),
                    Row(
                      children: [
                        Expanded(child: _TimeTile(icon: Icons.bedtime_rounded, label: 'Bedtime', time: tod(_bed), color: AppColors.lavender, onTap: () => _pickTime(true))),
                        const SizedBox(width: 12),
                        Expanded(child: _TimeTile(icon: Icons.wb_sunny_rounded, label: 'Wake up', time: tod(_wake), color: AppColors.amber, onTap: () => _pickTime(false))),
                      ],
                    ),
                    const SizedBox(height: 10),
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 300),
                      child: Text(
                        _hoursInBed + 0.01 < _goal
                            ? 'Heads up: this window gives ${_hoursInBed.toStringAsFixed(1)}h in bed — less than your ${_goal.toStringAsFixed(1)}h goal.'
                            : 'This window gives ${_hoursInBed.toStringAsFixed(1)}h in bed. ',
                        key: ValueKey(_hoursInBed + _goal),
                        style: AppText.body(12.5, color: _hoursInBed + 0.01 < _goal ? AppColors.amber : AppColors.textLow),
                      ),
                    ),
                    const SectionHeader('Mode settings'),
                    GlassCard(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                      child: Column(
                        children: [
                          for (final key in _mode.settings)
                            Row(
                              children: [
                                Expanded(child: Text(key, style: AppText.body(14, color: AppColors.textHi, weight: FontWeight.w600))),
                                Switch(
                                  value: _settings[key] ?? false,
                                  onChanged: (v) => setState(() => _settings[key] = v),
                                ),
                              ],
                            ),
                        ],
                      ),
                    ),
                    if (_mode.id != 'doctor') ...[
                      OutlineButtonX(
                        label: 'Preview your ${_mode.name} space',
                        icon: Icons.auto_awesome_rounded,
                        color: _mode.colors.first,
                        onPressed: () => context.push('/hub/${_mode.id}'),
                      ),
                    ],
                    if (_mode.id == 'doctor') ...[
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
                      GlassCard(
                        child: Column(
                          children: [
                            for (final d in _dependents)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 12),
                                child: Row(
                                  children: [
                                    CircleAvatar(
                                      radius: 20,
                                      backgroundColor: _mode.colors.first.withValues(alpha: 0.25),
                                      child: Text(d.$1[0], style: AppText.display(15)),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(d.$1, style: AppText.body(14.5, color: AppColors.textHi, weight: FontWeight.w700)),
                                          Text(d.$2, style: AppText.body(12)),
                                        ],
                                      ),
                                    ),
                                    ChipTag(d.$3 ? 'Consented' : 'Pending', color: d.$3 ? AppColors.mint : AppColors.amber),
                                  ],
                                ),
                              ),
                            OutlineButtonX(
                              label: 'Invite someone',
                              icon: Icons.person_add_alt_1_rounded,
                              color: _mode.colors.first,
                              onPressed: () => showNuviaSnack(context, 'Invite link copied — they\'ll need to accept sharing'),
                            ),
                          ],
                        ),
                      ),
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

  Widget _header(BuildContext context) {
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
              child: CircleIconButton(icon: Icons.arrow_back_rounded, onTap: () => context.pop()),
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
                  Text(_mode.tagline, style: AppText.body(14, color: Colors.white70)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TimeTile extends StatelessWidget {
  const _TimeTile({required this.icon, required this.label, required this.time, required this.color, required this.onTap});
  final IconData icon;
  final String label, time;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      onTap: onTap,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: color, size: 18),
              const SizedBox(width: 6),
              Text(label, style: AppText.body(12.5, weight: FontWeight.w700)),
            ],
          ),
          const SizedBox(height: 8),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 300),
            transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
            child: Text(time, key: ValueKey(time), style: AppText.display(26)),
          ),
          Text('Tap to change', style: AppText.body(11, color: AppColors.textLow)),
        ],
      ),
    );
  }
}
