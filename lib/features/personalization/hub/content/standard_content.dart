import 'package:material_ui/material_ui.dart';

import '../mode_content.dart';

/// Standard mode space: greeting, header motif and its sections.
const standardContent = ModeContent(
  greeting: 'Your calm night starts here',
  headline: 'Simple, balanced and steady.',
  motif: MotifStyle.twinkle,
  icons: [
    Icons.nights_stay_rounded,
    Icons.star_rounded,
    Icons.bedtime_rounded,
    Icons.auto_awesome_rounded,
    Icons.cloud_rounded
  ],
  sections: [
    HubSection('Tonight\'s wind-down', 'Three small habits that make a big difference', [
      HubItem(
        icon: Icons.lightbulb_rounded,
        title: 'Dim and cool',
        subtitle: 'Tell your body it is nearly time',
        tag: '60 min before bed',
        meta: '1 min',
        intro: 'Light and temperature are the strongest signals for sleepiness.',
        steps: [
          'Lower the lights or use a warm lamp.',
          'Aim for a cool, comfortable room.',
          'Put your phone on the charger across the room.'
        ],
      ),
      HubItem(
        icon: Icons.air_rounded,
        title: '4-7-8 breathing',
        subtitle: 'A slow breath that settles the mind',
        tag: 'Breathing',
        meta: '3 min',
        steps: [
          'Breathe in through your nose for 4 counts.',
          'Hold gently for 7 counts.',
          'Breathe out slowly for 8 counts.',
          'Repeat four times.'
        ],
      ),
      HubItem(
        icon: Icons.phone_android_rounded,
        title: 'Screen sunset',
        subtitle: 'Give your eyes a break',
        tag: 'Habit',
        meta: '30 min',
        steps: [
          'Pick a time 30 minutes before bed.',
          'Switch screens off or to night mode.',
          'Read, stretch or listen to calm music instead.'
        ],
      ),
    ]),
    HubSection(
        'Sleep smarter',
        'Ideas for tomorrow',
        [
          HubItem(
              icon: Icons.wb_sunny_rounded,
              title: 'Morning light',
              subtitle: '10 minutes outside',
              tag: 'Tip',
              meta: '10 min',
              steps: ['Step outside within an hour of waking.', 'Face the sky (not the sun) for 10 minutes.']),
          HubItem(
              icon: Icons.coffee_rounded,
              title: 'Caffeine cut-off',
              subtitle: 'Keep the afternoon clear',
              tag: 'Tip',
              meta: 'Daily',
              steps: ['Last coffee about 8 hours before bed.', 'Try a herbal tea in the evening.']),
          HubItem(
              icon: Icons.schedule_rounded,
              title: 'Same wake time',
              subtitle: 'Your body loves routine',
              tag: 'Tip',
              meta: 'Daily',
              steps: ['Pick a wake time you can keep, even on weekends.', 'Stay within 30 minutes of it.']),
        ],
        layout: HubLayout.carousel),
  ],
);
