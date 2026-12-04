import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/providers.dart';
import '../../../core/models/guardian.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/glass_card.dart';

Future<void> showJournalSheet(BuildContext context) => showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true, // above the tab bar
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const _JournalSheet(),
    );

class _JournalSheet extends ConsumerStatefulWidget {
  const _JournalSheet();

  @override
  ConsumerState<_JournalSheet> createState() => _JournalSheetState();
}

class _JournalSheetState extends ConsumerState<_JournalSheet> {
  int _coffee = 1;
  double _exercise = 30;
  int _stress = 3;
  double _screen = 60;
  final _note = TextEditingController();

  static const _moods = [
    Icons.sentiment_very_satisfied_rounded,
    Icons.sentiment_satisfied_rounded,
    Icons.sentiment_neutral_rounded,
    Icons.sentiment_dissatisfied_rounded,
    Icons.sentiment_very_dissatisfied_rounded,
  ];

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  void _save() {
    ref.read(journalProvider.notifier).add(JournalEntry(
          date: DateTime.now(),
          caffeineCups: _coffee,
          exerciseMin: _exercise.round(),
          stress: _stress,
          screenMin: _screen.round(),
          note: _note.text.trim(),
        ));
    Navigator.pop(context);
    showNuviaSnack(context, 'Journal saved — NUVIA will look for patterns');
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Container(
        margin: const EdgeInsets.all(10),
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(30),
          border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
        ),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(width: 40, height: 4, decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(4))),
                ),
                const SizedBox(height: 16),
                Text('Today\'s lifestyle journal', style: AppText.display(20)),
                const SizedBox(height: 4),
                Text('Helps the AI connect your day with your night.', style: AppText.body(13)),
                const SizedBox(height: 20),
                _label(Icons.local_cafe_rounded, 'Caffeine', AppColors.amber, '$_coffee cup${_coffee == 1 ? '' : 's'}'),
                const SizedBox(height: 8),
                Row(
                  children: [
                    for (var i = 0; i <= 5; i++)
                      Expanded(
                        child: Pressable(
                          onTap: () => setState(() => _coffee = i),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 250),
                            margin: const EdgeInsets.symmetric(horizontal: 3),
                            height: 42,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(14),
                              color: i <= _coffee && i > 0 ? AppColors.amber.withValues(alpha: 0.25) : Colors.white.withValues(alpha: 0.05),
                              border: Border.all(color: i == _coffee ? AppColors.amber : Colors.transparent),
                            ),
                            alignment: Alignment.center,
                            child: Text('$i', style: AppText.body(14, color: AppColors.textHi, weight: FontWeight.w800)),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 18),
                _label(Icons.directions_run_rounded, 'Exercise', AppColors.mint, '${_exercise.round()} min'),
                Slider(value: _exercise, min: 0, max: 120, divisions: 24, onChanged: (v) => setState(() => _exercise = v)),
                _label(Icons.phone_iphone_rounded, 'Screen time before bed', AppColors.sky, '${_screen.round()} min'),
                Slider(value: _screen, min: 0, max: 180, divisions: 18, onChanged: (v) => setState(() => _screen = v)),
                _label(Icons.psychology_rounded, 'Stress', AppColors.coral, const ['Very low', 'Low', 'Medium', 'High', 'Very high'][_stress - 1]),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    for (var i = 0; i < 5; i++)
                      Pressable(
                        onTap: () => setState(() => _stress = i + 1),
                        child: AnimatedScale(
                          scale: _stress == i + 1 ? 1.25 : 1,
                          duration: const Duration(milliseconds: 300),
                          curve: Curves.easeOutBack,
                          child: Icon(
                            _moods[i],
                            size: 36,
                            color: _stress == i + 1 ? Color.lerp(AppColors.mint, AppColors.coral, i / 4) : AppColors.textLow,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 18),
                NuviaTextField(controller: _note, label: 'Anything else? (optional)', icon: Icons.edit_note_rounded),
                const SizedBox(height: 20),
                GradientButton(label: 'Save entry', icon: Icons.check_rounded, onPressed: _save),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _label(IconData icon, String text, Color color, String value) => Row(
        children: [
          Icon(icon, color: color, size: 18),
          const SizedBox(width: 8),
          Text(text, style: AppText.body(14, color: AppColors.textHi, weight: FontWeight.w700)),
          const Spacer(),
          Text(value, style: AppText.body(13, color: color, weight: FontWeight.w800)),
        ],
      );
}
