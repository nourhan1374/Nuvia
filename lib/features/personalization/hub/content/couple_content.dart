import 'package:material_ui/material_ui.dart';

import '../mode_content.dart';

/// Couple mode space: greeting, header motif and its sections.
const coupleContent = ModeContent(
  greeting: 'Better sleep, together',
  headline: 'Two sleepers, one calm room.',
  motif: MotifStyle.orbit,
  icons: [Icons.favorite_rounded, Icons.favorite_border_rounded, Icons.nights_stay_rounded, Icons.star_rounded],
  sections: [
    HubSection(
        'Sleeping side by side',
        'Small changes for two',
        [
          HubItem(
              icon: Icons.bed_rounded,
              title: 'Two blankets',
              subtitle: 'Keep the cuddles, lose the tug-of-war',
              tag: 'Comfort',
              meta: 'Tonight',
              steps: [
                'Use one blanket each on the same bed.',
                'Pick a mattress topper or pillow that suits each side.'
              ]),
          HubItem(
              icon: Icons.alarm_rounded,
              title: 'Quiet alarm',
              subtitle: 'Wake one without the other',
              tag: 'Alarm',
              meta: '1 min',
              steps: ['Use a gentle, vibrating or sunrise alarm.', 'Place the phone on your own side.']),
          HubItem(
              icon: Icons.air_rounded,
              title: 'Back-to-back breathing',
              subtitle: 'A calm minute together',
              tag: 'Wind-down',
              meta: '2 min',
              steps: [
                'Lie back to back, or hold hands.',
                'Breathe slowly together for 2 minutes.',
                'Say one good thing about your day.'
              ]),
        ],
        layout: HubLayout.carousel),
    HubSection('Talk it through', 'Kind ways to fix common clashes', [
      HubItem(
          icon: Icons.schedule_rounded,
          title: 'Different bedtimes',
          subtitle: 'One sleeps early, one late',
          tag: 'Tip',
          meta: '5 min',
          steps: ['Agree a quiet routine for whoever comes to bed later.', 'Use a low lamp and keep screens silent.']),
      HubItem(
          icon: Icons.thermostat_rounded,
          title: 'Room temperature',
          subtitle: 'Hot sleeper, cold sleeper',
          tag: 'Tip',
          meta: '5 min',
          steps: ['Set the room slightly cool.', 'The colder sleeper adds layers or a throw.']),
      HubItem(
          icon: Icons.volume_off_rounded,
          title: 'Snoring and restlessness',
          subtitle: 'Check your reports together',
          tag: 'Tip',
          meta: '5 min',
          steps: [
            'Compare your two sleep reports without blame.',
            'Try side-sleeping and a regular schedule.',
            'Talk to a doctor if it keeps happening.'
          ]),
    ]),
  ],
);
