import 'package:material_ui/material_ui.dart';

import '../mode_content.dart';

/// Elderly mode space: greeting, header motif and its sections.
const elderlyContent = ModeContent(
  greeting: 'Rest easy, stay safe',
  headline: 'Gentle routines and quiet peace of mind.',
  motif: MotifStyle.breathe,
  icons: [Icons.spa_rounded, Icons.favorite_rounded, Icons.local_florist_rounded, Icons.wb_sunny_rounded],
  // The pop-up tips were replaced by one simple health tip in the Elderly panel.
  sections: [],
);
