import 'package:material_ui/material_ui.dart';

import '../mode_content.dart';

/// Athlete mode space: greeting, header motif and its sections.
const athleteContent = ModeContent(
  greeting: 'Recover like a pro',
  headline: 'Sleep is your best training session.',
  motif: MotifStyle.pulse,
  icons: [
    Icons.directions_run_rounded,
    Icons.bolt_rounded,
    Icons.favorite_rounded,
    Icons.fitness_center_rounded,
    Icons.emoji_events_rounded
  ],
  sections: [
    HubSection(
        'Recovery toolkit',
        'Do these after training',
        [
          HubItem(
              icon: Icons.directions_run_rounded,
              title: '10-minute cool-down',
              subtitle: 'Bring your heart rate down',
              tag: 'After training',
              meta: '10 min',
              steps: [
                'Walk easy for 5 minutes.',
                'Stretch calves, hips and shoulders for 5 minutes.',
                'Breathe slowly through the nose.'
              ]),
          HubItem(
              icon: Icons.water_drop_rounded,
              title: 'Refuel window',
              subtitle: 'Water and a proper meal',
              tag: 'Nutrition',
              meta: '60 min',
              steps: [
                'Drink water within 30 minutes.',
                'Eat protein and carbs within 1–2 hours.',
                'Keep the last big meal 2–3 hours before bed.'
              ]),
          HubItem(
              icon: Icons.self_improvement_rounded,
              title: 'Mobility before bed',
              subtitle: 'Loosen up, switch off',
              tag: 'Evening',
              meta: '8 min',
              steps: [
                'Hip openers, 1 minute each side.',
                'Hamstring stretch, 1 minute each side.',
                'Finish with 10 slow belly breaths.'
              ]),
        ],
        layout: HubLayout.carousel),
    HubSection('Performance & sleep', 'Make sleep part of your plan', [
      HubItem(
          icon: Icons.emoji_events_rounded,
          title: 'Bank sleep before match day',
          subtitle: 'Extra rest in the days before',
          tag: 'Competition',
          meta: '3 nights',
          steps: [
            'Add 30–60 minutes of sleep for 3 nights before.',
            'Keep your normal wake time on match morning.',
            'Skip new foods and late screens.'
          ]),
      HubItem(
          icon: Icons.battery_charging_full_rounded,
          title: 'Pay back sleep debt',
          subtitle: 'After a hard block',
          tag: 'Recovery',
          meta: '1 week',
          steps: [
            'Go to bed 30 minutes earlier for a week.',
            'Keep one easy day after hard sessions.',
            'Watch your recovery score climb.'
          ]),
      HubItem(
          icon: Icons.nightlight_round,
          title: 'Evening training wind-down',
          subtitle: 'When you train late',
          tag: 'Routine',
          meta: '45 min',
          steps: [
            'Finish hard efforts 3 hours before bed when you can.',
            'Take a warm shower afterwards.',
            'Dim lights and eat something light.'
          ]),
    ]),
  ],
);
