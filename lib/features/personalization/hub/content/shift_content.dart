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
  sections: [
    HubSection('Shift planner', 'Build a rhythm around your rota', [
      HubItem(
          icon: Icons.anchor_rounded,
          title: 'Anchor sleep',
          subtitle: 'One block that never moves',
          tag: 'Core habit',
          meta: '4 h',
          steps: [
            'Pick 4 hours of sleep you keep every day.',
            'Add extra sleep around it as your shift allows.',
            'Protect it: phone on silent, door sign up.'
          ]),
      HubItem(
          icon: Icons.wb_sunny_rounded,
          title: 'Light plan',
          subtitle: 'Use light as a switch',
          tag: 'Body clock',
          meta: 'Every shift',
          steps: [
            'Get bright light at the start of a night shift.',
            'Wear sunglasses on the drive home.',
            'Make the bedroom as dark as you can.'
          ]),
      HubItem(
          icon: Icons.coffee_rounded,
          title: 'Caffeine window',
          subtitle: 'Coffee early, not late',
          tag: 'Habit',
          meta: 'Every shift',
          steps: [
            'Have caffeine in the first half of your shift.',
            'Stop 6 hours before your sleep.',
            'Switch to water and a light snack.'
          ]),
    ]),
    HubSection(
        'Reset between shifts',
        'For fast turnarounds',
        [
          HubItem(
              icon: Icons.bolt_rounded,
              title: 'Pre-shift nap',
              subtitle: 'Bank a little energy',
              tag: 'Nap',
              meta: '30 min',
              steps: [
                'Nap 1–2 hours before your night shift.',
                'Keep it under 30 minutes.',
                'Splash cold water on your face afterwards.'
              ]),
          HubItem(
              icon: Icons.nightlight_round,
              title: 'Post-shift wind-down',
              subtitle: 'Switch off before day sleep',
              tag: 'Routine',
              meta: '20 min',
              steps: [
                'Light snack, no heavy meal.',
                'Warm shower, dim lights.',
                'Eye mask and earplugs on, then sleep.'
              ]),
          HubItem(
              icon: Icons.event_repeat_rounded,
              title: 'Days-off reset',
              subtitle: 'Ease back to a normal rhythm',
              tag: 'Plan',
              meta: '2 days',
              steps: [
                'Shift your bedtime by 1–2 hours a day.',
                'Get morning light on day one.',
                'Keep a regular wake time on day two.'
              ]),
        ],
        layout: HubLayout.carousel),
  ],
);
