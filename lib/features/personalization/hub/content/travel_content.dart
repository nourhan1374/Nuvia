import 'package:material_ui/material_ui.dart';

import '../mode_content.dart';

/// Travel & Jet Lag mode space: greeting, header motif and its sections.
const travelContent = ModeContent(
  greeting: 'Land feeling like yourself',
  headline: 'Move your body clock gently.',
  motif: MotifStyle.drift,
  icons: [
    Icons.flight_takeoff_rounded,
    Icons.public_rounded,
    Icons.schedule_rounded,
    Icons.luggage_rounded,
    Icons.cloud_rounded
  ],
  // The pop-up tips were replaced by one small health tip in the Travel panel.
  sections: [],
);
