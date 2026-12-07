import 'package:material_ui/material_ui.dart';

import '../mode_content.dart';

/// Elderly mode space: greeting, header motif and its sections.
const elderlyContent = ModeContent(
  greeting: 'Rest easy, stay safe',
  headline: 'Gentle routines and quiet peace of mind.',
  motif: MotifStyle.breathe,
  icons: [Icons.spa_rounded, Icons.favorite_rounded, Icons.local_florist_rounded, Icons.wb_sunny_rounded],
  sections: [
    HubSection('Gentle daily rhythm', 'Easy habits that help sleep', [
      HubItem(
          icon: Icons.wb_sunny_rounded,
          title: 'Morning light walk',
          subtitle: 'A little daylight each day',
          tag: 'Morning',
          meta: '15 min',
          steps: [
            'Step outside after breakfast.',
            'Walk slowly for about 15 minutes.',
            'Sit in the sun for a few minutes.'
          ]),
      HubItem(
          icon: Icons.local_cafe_rounded,
          title: 'Warm evening drink',
          subtitle: 'Caffeine-free',
          tag: 'Evening',
          meta: '10 min',
          steps: [
            'Choose warm milk or herbal tea.',
            'Drink it an hour before bed.',
            'Go to the bathroom before lying down.'
          ]),
      HubItem(
          icon: Icons.self_improvement_rounded,
          title: 'Gentle stretches',
          subtitle: 'Easy on the joints',
          tag: 'Evening',
          meta: '6 min',
          steps: ['Roll your shoulders slowly.', 'Stretch your neck side to side.', 'Take 10 slow, deep breaths.']),
    ]),
    HubSection(
        'Safe nights',
        'Peace of mind for everyone',
        [
          HubItem(
              icon: Icons.lightbulb_rounded,
              title: 'Night-light path',
              subtitle: 'From bed to bathroom',
              tag: 'Safety',
              meta: 'One-time',
              steps: [
                'Place soft night-lights along the path.',
                'Clear rugs and cables from the floor.',
                'Keep slippers beside the bed.'
              ]),
          HubItem(
              icon: Icons.sensors_rounded,
              title: 'Bed-exit alerts',
              subtitle: 'Family is told if something is wrong',
              tag: 'Mattress',
              meta: 'Always on',
              steps: [
                'The mattress notices when someone gets up.',
                'If they do not return, family gets a gentle alert.'
              ]),
          HubItem(
              icon: Icons.medication_rounded,
              title: 'Medication reminders',
              subtitle: 'Ask your doctor about timing',
              tag: 'Health',
              meta: 'Daily',
              steps: [
                'Keep a simple list of daily medicines.',
                'Ask your doctor or pharmacist if any affect sleep.',
                'Set one reminder, not many.'
              ]),
        ],
        layout: HubLayout.carousel),
  ],
);
