import 'package:material_ui/material_ui.dart';

import '../mode_content.dart';

/// Caretaker mode space: greeting, header motif and its sections.
const caretakerContent = ModeContent(
  greeting: 'Care without the worry',
  headline: 'Know they are resting well, even from afar.',
  motif: MotifStyle.breathe,
  icons: [Icons.volunteer_activism_rounded, Icons.favorite_rounded, Icons.shield_rounded, Icons.spa_rounded],
  sections: [
    HubSection('People you care for', 'Only what they chose to share', [
      HubItem(
        icon: Icons.person_rounded,
        title: 'Mom',
        subtitle: 'Asleep since 22:40 · calm night',
        tag: 'Calm',
        meta: 'Live',
        intro: 'Mom is resting well tonight.',
        steps: ['Heart rate steady around 62 bpm.', 'No bed exits so far.', 'Shared: vitals and bed-exit alerts.'],
      ),
      HubItem(
        icon: Icons.person_rounded,
        title: 'Grandpa',
        subtitle: 'Asleep since 23:15 · one bathroom trip',
        tag: 'Calm',
        meta: 'Live',
        intro: 'Grandpa got up once and came back safely.',
        steps: ['Returned to bed after 6 minutes.', 'Breathing steady.', 'Shared: alerts only.'],
      ),
    ]),
    HubSection('When something looks off', 'Calm steps to follow', [
      HubItem(
          icon: Icons.bed_rounded,
          title: 'Did not return to bed',
          subtitle: 'After a bed exit',
          tag: 'Alert',
          meta: '10 min',
          steps: [
            'Call or message them first.',
            'Ask a neighbour or family member to check.',
            'If you cannot reach them, call local emergency services.'
          ]),
      HubItem(
          icon: Icons.air_rounded,
          title: 'Unusual breathing',
          subtitle: 'Pattern outside their normal',
          tag: 'Alert',
          meta: '5 min',
          steps: [
            'Check the sleep report for the pattern.',
            'Talk to them in the morning.',
            'Share the report with their doctor.'
          ]),
      HubItem(
          icon: Icons.contacts_rounded,
          title: 'Escalation contacts',
          subtitle: 'Who gets called, and when',
          tag: 'Plan',
          meta: '5 min',
          steps: [
            'Add a second person who can respond.',
            'Agree who acts first at night.',
            'Keep emergency numbers where everyone can see them.'
          ]),
    ]),
    HubSection(
        'Look after yourself',
        'Caring is tiring too',
        [
          HubItem(
              icon: Icons.groups_rounded,
              title: 'Share the load',
              subtitle: 'You do not have to do it all',
              tag: 'For you',
              meta: 'This week',
              steps: ['Ask one person to take a night.', 'Write down what helps so others can step in.']),
          HubItem(
              icon: Icons.free_breakfast_rounded,
              title: 'Short breaks',
              subtitle: 'Ten minutes just for you',
              tag: 'For you',
              meta: '10 min',
              steps: ['Step outside or make a warm drink.', 'No phone, no tasks.']),
          HubItem(
              icon: Icons.bedtime_rounded,
              title: 'Sleep while they sleep',
              subtitle: 'Protect your own rest',
              tag: 'For you',
              meta: 'Tonight',
              steps: ['Set alerts to critical-only overnight.', 'Let the app watch so you can rest.']),
        ],
        layout: HubLayout.carousel),
  ],
);
