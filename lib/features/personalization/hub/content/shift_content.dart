import 'package:material_ui/material_ui.dart';

import '../mode_content.dart';

/// Shift Worker mode space: greeting, header motif and its sections.
const shiftContent = ModeContent(
  greeting: 'Your clock, your rules',
  headline: 'Make any hour a good hour to sleep.',
  motif: MotifStyle.orbit,
  icons: [
    Icons.wb_sunny_rounded,
    Icons.bedtime_rounded,
    Icons.schedule_rounded,
    Icons.coffee_rounded,
    Icons.nights_stay_rounded
  ],
  // Tips removed (Shift Worker focuses on the rota, sleep windows and baselines).
  sections: [],
);
