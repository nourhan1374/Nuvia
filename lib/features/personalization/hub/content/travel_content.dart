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
  sections: [
    HubSection('Jet-lag plan', 'Before, during and after', [
      HubItem(
          icon: Icons.event_rounded,
          title: 'Before you fly',
          subtitle: 'Start shifting early',
          tag: '3 days out',
          meta: '3 days',
          steps: [
            'Move bedtime 1 hour a day toward your destination.',
            'Move meals the same way.',
            'Pack an eye mask and earplugs.'
          ]),
      HubItem(
          icon: Icons.flight_takeoff_rounded,
          title: 'On the plane',
          subtitle: 'Set your watch and your habits',
          tag: 'In flight',
          meta: 'Flight',
          steps: [
            'Set your watch to destination time.',
            'Sleep only if it is night there.',
            'Drink water and walk the aisle now and then.'
          ]),
      HubItem(
          icon: Icons.wb_sunny_rounded,
          title: 'First day there',
          subtitle: 'Light is your best helper',
          tag: 'Arrival',
          meta: 'Day 1',
          steps: [
            'Get outside in daylight as soon as you can.',
            'Eat at local meal times.',
            'Keep naps under 30 minutes.'
          ]),
    ]),
    HubSection(
        'Quick fixes',
        'For the first few days',
        [
          HubItem(
              icon: Icons.light_mode_rounded,
              title: 'Smart light',
              subtitle: 'Bright mornings, dim evenings',
              tag: 'Body clock',
              meta: 'Daily',
              steps: ['Morning: bright light helps you shift earlier.', 'Evening: dim lights help you wind down.']),
          HubItem(
              icon: Icons.water_drop_rounded,
              title: 'Stay hydrated',
              subtitle: 'Dry cabins add to tiredness',
              tag: 'Health',
              meta: 'Daily',
              steps: ['Drink water through the day.', 'Go easy on alcohol and caffeine.']),
          HubItem(
              icon: Icons.restaurant_rounded,
              title: 'Meal timing',
              subtitle: 'Food tells your body the time',
              tag: 'Body clock',
              meta: 'Daily',
              steps: ['Eat meals at local times from day one.', 'Keep the last meal light.']),
        ],
        layout: HubLayout.carousel),
  ],
);
