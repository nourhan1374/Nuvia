import 'package:material_ui/material_ui.dart';

import '../mode_content.dart';

/// Student mode space: greeting, header motif and its sections.
const studentContent = ModeContent(
  greeting: 'Study hard, sleep smart',
  headline: 'Rest is part of your exam plan.',
  motif: MotifStyle.twinkle,
  icons: [
    Icons.school_rounded,
    Icons.menu_book_rounded,
    Icons.lightbulb_rounded,
    Icons.edit_rounded,
    Icons.star_rounded,
    Icons.timer_rounded
  ],
  sections: [
    HubSection('Rest-smart study plan', 'Sleep is when memories are stored', [
      HubItem(
        icon: Icons.school_rounded,
        title: 'Exam-week sleep plan',
        subtitle: 'Keep your brain at its sharpest',
        tag: 'Plan',
        meta: '5 days',
        steps: [
          'Keep the same wake time all week (within 30 minutes).',
          'Stop new material 90 minutes before bed; only review.',
          'Protect 7+ hours: it beats a last-minute all-nighter.',
          'The night before: light review, pack your bag, lights out on time.'
        ],
      ),
      HubItem(
        icon: Icons.edit_rounded,
        title: 'Brain dump before bed',
        subtitle: 'Get tomorrow out of your head',
        tag: 'Routine',
        meta: '5 min',
        steps: [
          'Write your top 3 priorities for tomorrow.',
          'Write any worries, one line each.',
          'Close the notebook. They are safe until morning.'
        ],
      ),
      HubItem(
        icon: Icons.coffee_rounded,
        title: 'Caffeine curfew',
        subtitle: 'Energy drinks hide tiredness, not debt',
        tag: 'Habit',
        meta: 'Daily',
        steps: [
          'Last coffee or energy drink by 2 pm.',
          'Switch to water or tea after lunch.',
          'Notice how much faster you fall asleep.'
        ],
      ),
    ]),
    HubSection(
        'Quick resets',
        'Small tools between study blocks',
        [
          HubItem(
              icon: Icons.bolt_rounded,
              title: '20-minute power nap',
              subtitle: 'Recharge without grogginess',
              tag: 'Nap',
              meta: '20 min',
              steps: [
                'Nap before 3 pm.',
                'Set a timer for 20 minutes.',
                'Lie down, eyes closed. Even resting counts.',
                'Get light and water when you wake.'
              ]),
          HubItem(
              icon: Icons.timer_rounded,
              title: 'Focus sprint 25/5',
              subtitle: 'Short bursts, real breaks',
              tag: 'Focus',
              meta: '30 min',
              steps: [
                'Study for 25 minutes, phone away.',
                'Break for 5 minutes: stretch, no screens.',
                'After four rounds, take a 20-minute break.'
              ]),
          HubItem(
              icon: Icons.self_improvement_rounded,
              title: 'Calm the exam nerves',
              subtitle: 'Box breathing',
              tag: 'Breathing',
              meta: '2 min',
              steps: [
                'Breathe in for 4 counts.',
                'Hold for 4.',
                'Breathe out for 4.',
                'Hold for 4. Repeat five times.'
              ]),
        ],
        layout: HubLayout.carousel),
  ],
);
