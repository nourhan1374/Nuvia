import 'package:material_ui/material_ui.dart';

import '../mode_content.dart';

/// Couple mode space: greeting, header motif and its sections.
const coupleContent = ModeContent(
  greeting: 'Better sleep, together',
  headline: 'Two sleepers, one calm room.',
  motif: MotifStyle.orbit,
  icons: [Icons.favorite_rounded, Icons.favorite_border_rounded, Icons.nights_stay_rounded, Icons.star_rounded],
  // Tips removed: Couple mode focuses on the bed, both sides and privacy.
  sections: [],
);
