import 'package:material_ui/material_ui.dart';

/// How the floating icons in a mode's header move. Each mode gets its own.
enum MotifStyle { rise, orbit, pulse, drift, twinkle, breathe }

enum HubLayout { carousel, list }

/// One tappable thing inside a mode space: a game, a story, a tip, a routine…
class HubItem {
  const HubItem({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.tag,
    this.meta = '',
    this.intro = '',
    this.steps = const [],
    this.paragraphs = const [],
    this.ages = const [],
    this.challenges = const [],
    this.cta = 'Got it',
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String tag; // small label, e.g. "Calm-down game"
  final String meta; // e.g. "3 min"
  final String intro;
  final List<String> steps; // numbered how-to
  final List<String> paragraphs; // story text
  final List<int> ages; // Baby & Parent only: 0 = 0–1, 1 = 2–4, 2 = 5–8. Empty = all
  final List<String> challenges; // Baby & Parent only. Empty = all
  final String cta;

  bool get isStory => paragraphs.isNotEmpty;
}

class HubSection {
  const HubSection(this.title, this.subtitle, this.items, {this.layout = HubLayout.list, this.kind = ''});
  final String title;
  final String subtitle;
  final List<HubItem> items;
  final HubLayout layout;
  final String kind; // 'stories' marks where "Tonight's pick" comes from
}

class ModeContent {
  const ModeContent({
    required this.greeting,
    required this.headline,
    required this.motif,
    required this.icons,
    required this.sections,
  });

  final String greeting;
  final String headline;
  final MotifStyle motif;
  final List<IconData> icons;
  final List<HubSection> sections;

  static ModeContent of(String id) => _all[id] ?? _all['standard']!;

  static const ageBands = ['0–1 yrs', '2–4 yrs', '5–8 yrs'];

  static const challengeOptions = [
    ('settle', "Won't settle"),
    ('wake', 'Night wakings'),
    ('fears', 'Nightmares'),
    ('anxious', 'Clingy at bedtime'),
  ];

  static const _all = <String, ModeContent>{
    // ───────────────────────── Standard
    'standard': ModeContent(
      greeting: 'Your calm night starts here',
      headline: 'Simple, balanced and steady.',
      motif: MotifStyle.twinkle,
      icons: [Icons.nights_stay_rounded, Icons.star_rounded, Icons.bedtime_rounded, Icons.auto_awesome_rounded, Icons.cloud_rounded],
      sections: [
        HubSection('Tonight\'s wind-down', 'Three small habits that make a big difference', [
          HubItem(
            icon: Icons.lightbulb_rounded,
            title: 'Dim and cool',
            subtitle: 'Tell your body it is nearly time',
            tag: '60 min before bed',
            meta: '1 min',
            intro: 'Light and temperature are the strongest signals for sleepiness.',
            steps: ['Lower the lights or use a warm lamp.', 'Aim for a cool, comfortable room.', 'Put your phone on the charger across the room.'],
          ),
          HubItem(
            icon: Icons.air_rounded,
            title: '4-7-8 breathing',
            subtitle: 'A slow breath that settles the mind',
            tag: 'Breathing',
            meta: '3 min',
            steps: ['Breathe in through your nose for 4 counts.', 'Hold gently for 7 counts.', 'Breathe out slowly for 8 counts.', 'Repeat four times.'],
          ),
          HubItem(
            icon: Icons.phone_android_rounded,
            title: 'Screen sunset',
            subtitle: 'Give your eyes a break',
            tag: 'Habit',
            meta: '30 min',
            steps: ['Pick a time 30 minutes before bed.', 'Switch screens off or to night mode.', 'Read, stretch or listen to calm music instead.'],
          ),
        ]),
        HubSection('Sleep smarter', 'Ideas for tomorrow', [
          HubItem(icon: Icons.wb_sunny_rounded, title: 'Morning light', subtitle: '10 minutes outside', tag: 'Tip', meta: '10 min', steps: ['Step outside within an hour of waking.', 'Face the sky (not the sun) for 10 minutes.']),
          HubItem(icon: Icons.coffee_rounded, title: 'Caffeine cut-off', subtitle: 'Keep the afternoon clear', tag: 'Tip', meta: 'Daily', steps: ['Last coffee about 8 hours before bed.', 'Try a herbal tea in the evening.']),
          HubItem(icon: Icons.schedule_rounded, title: 'Same wake time', subtitle: 'Your body loves routine', tag: 'Tip', meta: 'Daily', steps: ['Pick a wake time you can keep, even on weekends.', 'Stay within 30 minutes of it.']),
        ], layout: HubLayout.carousel),
      ],
    ),

    // ───────────────────────── Student
    'student': ModeContent(
      greeting: 'Study hard, sleep smart',
      headline: 'Rest is part of your exam plan.',
      motif: MotifStyle.twinkle,
      icons: [Icons.school_rounded, Icons.menu_book_rounded, Icons.lightbulb_rounded, Icons.edit_rounded, Icons.star_rounded, Icons.timer_rounded],
      sections: [
        HubSection('Rest-smart study plan', 'Sleep is when memories are stored', [
          HubItem(
            icon: Icons.school_rounded,
            title: 'Exam-week sleep plan',
            subtitle: 'Keep your brain at its sharpest',
            tag: 'Plan',
            meta: '5 days',
            steps: ['Keep the same wake time all week (within 30 minutes).', 'Stop new material 90 minutes before bed; only review.', 'Protect 7+ hours: it beats a last-minute all-nighter.', 'The night before: light review, pack your bag, lights out on time.'],
          ),
          HubItem(
            icon: Icons.edit_rounded,
            title: 'Brain dump before bed',
            subtitle: 'Get tomorrow out of your head',
            tag: 'Routine',
            meta: '5 min',
            steps: ['Write your top 3 priorities for tomorrow.', 'Write any worries, one line each.', 'Close the notebook. They are safe until morning.'],
          ),
          HubItem(
            icon: Icons.coffee_rounded,
            title: 'Caffeine curfew',
            subtitle: 'Energy drinks hide tiredness, not debt',
            tag: 'Habit',
            meta: 'Daily',
            steps: ['Last coffee or energy drink by 2 pm.', 'Switch to water or tea after lunch.', 'Notice how much faster you fall asleep.'],
          ),
        ]),
        HubSection('Quick resets', 'Small tools between study blocks', [
          HubItem(icon: Icons.bolt_rounded, title: '20-minute power nap', subtitle: 'Recharge without grogginess', tag: 'Nap', meta: '20 min', steps: ['Nap before 3 pm.', 'Set a timer for 20 minutes.', 'Lie down, eyes closed. Even resting counts.', 'Get light and water when you wake.']),
          HubItem(icon: Icons.timer_rounded, title: 'Focus sprint 25/5', subtitle: 'Short bursts, real breaks', tag: 'Focus', meta: '30 min', steps: ['Study for 25 minutes, phone away.', 'Break for 5 minutes: stretch, no screens.', 'After four rounds, take a 20-minute break.']),
          HubItem(icon: Icons.self_improvement_rounded, title: 'Calm the exam nerves', subtitle: 'Box breathing', tag: 'Breathing', meta: '2 min', steps: ['Breathe in for 4 counts.', 'Hold for 4.', 'Breathe out for 4.', 'Hold for 4. Repeat five times.']),
        ], layout: HubLayout.carousel),
      ],
    ),

    // ───────────────────────── Athlete
    'athlete': ModeContent(
      greeting: 'Recover like a pro',
      headline: 'Sleep is your best training session.',
      motif: MotifStyle.pulse,
      icons: [Icons.directions_run_rounded, Icons.bolt_rounded, Icons.favorite_rounded, Icons.fitness_center_rounded, Icons.emoji_events_rounded],
      sections: [
        HubSection('Recovery toolkit', 'Do these after training', [
          HubItem(icon: Icons.directions_run_rounded, title: '10-minute cool-down', subtitle: 'Bring your heart rate down', tag: 'After training', meta: '10 min', steps: ['Walk easy for 5 minutes.', 'Stretch calves, hips and shoulders for 5 minutes.', 'Breathe slowly through the nose.']),
          HubItem(icon: Icons.water_drop_rounded, title: 'Refuel window', subtitle: 'Water and a proper meal', tag: 'Nutrition', meta: '60 min', steps: ['Drink water within 30 minutes.', 'Eat protein and carbs within 1–2 hours.', 'Keep the last big meal 2–3 hours before bed.']),
          HubItem(icon: Icons.self_improvement_rounded, title: 'Mobility before bed', subtitle: 'Loosen up, switch off', tag: 'Evening', meta: '8 min', steps: ['Hip openers, 1 minute each side.', 'Hamstring stretch, 1 minute each side.', 'Finish with 10 slow belly breaths.']),
        ], layout: HubLayout.carousel),
        HubSection('Performance & sleep', 'Make sleep part of your plan', [
          HubItem(icon: Icons.emoji_events_rounded, title: 'Bank sleep before match day', subtitle: 'Extra rest in the days before', tag: 'Competition', meta: '3 nights', steps: ['Add 30–60 minutes of sleep for 3 nights before.', 'Keep your normal wake time on match morning.', 'Skip new foods and late screens.']),
          HubItem(icon: Icons.battery_charging_full_rounded, title: 'Pay back sleep debt', subtitle: 'After a hard block', tag: 'Recovery', meta: '1 week', steps: ['Go to bed 30 minutes earlier for a week.', 'Keep one easy day after hard sessions.', 'Watch your recovery score climb.']),
          HubItem(icon: Icons.nightlight_round, title: 'Evening training wind-down', subtitle: 'When you train late', tag: 'Routine', meta: '45 min', steps: ['Finish hard efforts 3 hours before bed when you can.', 'Take a warm shower afterwards.', 'Dim lights and eat something light.']),
        ]),
      ],
    ),

    // ───────────────────────── Shift worker
    'shift': ModeContent(
      greeting: 'Your clock, your rules',
      headline: 'Make any hour a good hour to sleep.',
      motif: MotifStyle.orbit,
      icons: [Icons.wb_sunny_rounded, Icons.bedtime_rounded, Icons.schedule_rounded, Icons.coffee_rounded, Icons.nights_stay_rounded],
      sections: [
        HubSection('Shift planner', 'Build a rhythm around your rota', [
          HubItem(icon: Icons.anchor_rounded, title: 'Anchor sleep', subtitle: 'One block that never moves', tag: 'Core habit', meta: '4 h', steps: ['Pick 4 hours of sleep you keep every day.', 'Add extra sleep around it as your shift allows.', 'Protect it: phone on silent, door sign up.']),
          HubItem(icon: Icons.wb_sunny_rounded, title: 'Light plan', subtitle: 'Use light as a switch', tag: 'Body clock', meta: 'Every shift', steps: ['Get bright light at the start of a night shift.', 'Wear sunglasses on the drive home.', 'Make the bedroom as dark as you can.']),
          HubItem(icon: Icons.coffee_rounded, title: 'Caffeine window', subtitle: 'Coffee early, not late', tag: 'Habit', meta: 'Every shift', steps: ['Have caffeine in the first half of your shift.', 'Stop 6 hours before your sleep.', 'Switch to water and a light snack.']),
        ]),
        HubSection('Reset between shifts', 'For fast turnarounds', [
          HubItem(icon: Icons.bolt_rounded, title: 'Pre-shift nap', subtitle: 'Bank a little energy', tag: 'Nap', meta: '30 min', steps: ['Nap 1–2 hours before your night shift.', 'Keep it under 30 minutes.', 'Splash cold water on your face afterwards.']),
          HubItem(icon: Icons.nightlight_round, title: 'Post-shift wind-down', subtitle: 'Switch off before day sleep', tag: 'Routine', meta: '20 min', steps: ['Light snack, no heavy meal.', 'Warm shower, dim lights.', 'Eye mask and earplugs on, then sleep.']),
          HubItem(icon: Icons.event_repeat_rounded, title: 'Days-off reset', subtitle: 'Ease back to a normal rhythm', tag: 'Plan', meta: '2 days', steps: ['Shift your bedtime by 1–2 hours a day.', 'Get morning light on day one.', 'Keep a regular wake time on day two.']),
        ], layout: HubLayout.carousel),
      ],
    ),

    // ───────────────────────── Travel
    'travel': ModeContent(
      greeting: 'Land feeling like yourself',
      headline: 'Move your body clock gently.',
      motif: MotifStyle.drift,
      icons: [Icons.flight_takeoff_rounded, Icons.public_rounded, Icons.schedule_rounded, Icons.luggage_rounded, Icons.cloud_rounded],
      sections: [
        HubSection('Jet-lag plan', 'Before, during and after', [
          HubItem(icon: Icons.event_rounded, title: 'Before you fly', subtitle: 'Start shifting early', tag: '3 days out', meta: '3 days', steps: ['Move bedtime 1 hour a day toward your destination.', 'Move meals the same way.', 'Pack an eye mask and earplugs.']),
          HubItem(icon: Icons.flight_takeoff_rounded, title: 'On the plane', subtitle: 'Set your watch and your habits', tag: 'In flight', meta: 'Flight', steps: ['Set your watch to destination time.', 'Sleep only if it is night there.', 'Drink water and walk the aisle now and then.']),
          HubItem(icon: Icons.wb_sunny_rounded, title: 'First day there', subtitle: 'Light is your best helper', tag: 'Arrival', meta: 'Day 1', steps: ['Get outside in daylight as soon as you can.', 'Eat at local meal times.', 'Keep naps under 30 minutes.']),
        ]),
        HubSection('Quick fixes', 'For the first few days', [
          HubItem(icon: Icons.light_mode_rounded, title: 'Smart light', subtitle: 'Bright mornings, dim evenings', tag: 'Body clock', meta: 'Daily', steps: ['Morning: bright light helps you shift earlier.', 'Evening: dim lights help you wind down.']),
          HubItem(icon: Icons.water_drop_rounded, title: 'Stay hydrated', subtitle: 'Dry cabins add to tiredness', tag: 'Health', meta: 'Daily', steps: ['Drink water through the day.', 'Go easy on alcohol and caffeine.']),
          HubItem(icon: Icons.restaurant_rounded, title: 'Meal timing', subtitle: 'Food tells your body the time', tag: 'Body clock', meta: 'Daily', steps: ['Eat meals at local times from day one.', 'Keep the last meal light.']),
        ], layout: HubLayout.carousel),
      ],
    ),

    // ───────────────────────── Couple
    'couple': ModeContent(
      greeting: 'Better sleep, together',
      headline: 'Two sleepers, one calm room.',
      motif: MotifStyle.orbit,
      icons: [Icons.favorite_rounded, Icons.favorite_border_rounded, Icons.nights_stay_rounded, Icons.star_rounded],
      sections: [
        HubSection('Sleeping side by side', 'Small changes for two', [
          HubItem(icon: Icons.bed_rounded, title: 'Two blankets', subtitle: 'Keep the cuddles, lose the tug-of-war', tag: 'Comfort', meta: 'Tonight', steps: ['Use one blanket each on the same bed.', 'Pick a mattress topper or pillow that suits each side.']),
          HubItem(icon: Icons.alarm_rounded, title: 'Quiet alarm', subtitle: 'Wake one without the other', tag: 'Alarm', meta: '1 min', steps: ['Use a gentle, vibrating or sunrise alarm.', 'Place the phone on your own side.']),
          HubItem(icon: Icons.air_rounded, title: 'Back-to-back breathing', subtitle: 'A calm minute together', tag: 'Wind-down', meta: '2 min', steps: ['Lie back to back, or hold hands.', 'Breathe slowly together for 2 minutes.', 'Say one good thing about your day.']),
        ], layout: HubLayout.carousel),
        HubSection('Talk it through', 'Kind ways to fix common clashes', [
          HubItem(icon: Icons.schedule_rounded, title: 'Different bedtimes', subtitle: 'One sleeps early, one late', tag: 'Tip', meta: '5 min', steps: ['Agree a quiet routine for whoever comes to bed later.', 'Use a low lamp and keep screens silent.']),
          HubItem(icon: Icons.thermostat_rounded, title: 'Room temperature', subtitle: 'Hot sleeper, cold sleeper', tag: 'Tip', meta: '5 min', steps: ['Set the room slightly cool.', 'The colder sleeper adds layers or a throw.']),
          HubItem(icon: Icons.volume_off_rounded, title: 'Snoring and restlessness', subtitle: 'Check your reports together', tag: 'Tip', meta: '5 min', steps: ['Compare your two sleep reports without blame.', 'Try side-sleeping and a regular schedule.', 'Talk to a doctor if it keeps happening.']),
        ]),
      ],
    ),

    // ───────────────────────── Elderly
    'elderly': ModeContent(
      greeting: 'Rest easy, stay safe',
      headline: 'Gentle routines and quiet peace of mind.',
      motif: MotifStyle.breathe,
      icons: [Icons.spa_rounded, Icons.favorite_rounded, Icons.local_florist_rounded, Icons.wb_sunny_rounded],
      sections: [
        HubSection('Gentle daily rhythm', 'Easy habits that help sleep', [
          HubItem(icon: Icons.wb_sunny_rounded, title: 'Morning light walk', subtitle: 'A little daylight each day', tag: 'Morning', meta: '15 min', steps: ['Step outside after breakfast.', 'Walk slowly for about 15 minutes.', 'Sit in the sun for a few minutes.']),
          HubItem(icon: Icons.local_cafe_rounded, title: 'Warm evening drink', subtitle: 'Caffeine-free', tag: 'Evening', meta: '10 min', steps: ['Choose warm milk or herbal tea.', 'Drink it an hour before bed.', 'Go to the bathroom before lying down.']),
          HubItem(icon: Icons.self_improvement_rounded, title: 'Gentle stretches', subtitle: 'Easy on the joints', tag: 'Evening', meta: '6 min', steps: ['Roll your shoulders slowly.', 'Stretch your neck side to side.', 'Take 10 slow, deep breaths.']),
        ]),
        HubSection('Safe nights', 'Peace of mind for everyone', [
          HubItem(icon: Icons.lightbulb_rounded, title: 'Night-light path', subtitle: 'From bed to bathroom', tag: 'Safety', meta: 'One-time', steps: ['Place soft night-lights along the path.', 'Clear rugs and cables from the floor.', 'Keep slippers beside the bed.']),
          HubItem(icon: Icons.sensors_rounded, title: 'Bed-exit alerts', subtitle: 'Family is told if something is wrong', tag: 'Mattress', meta: 'Always on', steps: ['The mattress notices when someone gets up.', 'If they do not return, family gets a gentle alert.']),
          HubItem(icon: Icons.medication_rounded, title: 'Medication reminders', subtitle: 'Ask your doctor about timing', tag: 'Health', meta: 'Daily', steps: ['Keep a simple list of daily medicines.', 'Ask your doctor or pharmacist if any affect sleep.', 'Set one reminder, not many.']),
        ], layout: HubLayout.carousel),
      ],
    ),

    // ───────────────────────── Caretaker
    'caretaker': ModeContent(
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
          HubItem(icon: Icons.bed_rounded, title: 'Did not return to bed', subtitle: 'After a bed exit', tag: 'Alert', meta: '10 min', steps: ['Call or message them first.', 'Ask a neighbour or family member to check.', 'If you cannot reach them, call local emergency services.']),
          HubItem(icon: Icons.air_rounded, title: 'Unusual breathing', subtitle: 'Pattern outside their normal', tag: 'Alert', meta: '5 min', steps: ['Check the sleep report for the pattern.', 'Talk to them in the morning.', 'Share the report with their doctor.']),
          HubItem(icon: Icons.contacts_rounded, title: 'Escalation contacts', subtitle: 'Who gets called, and when', tag: 'Plan', meta: '5 min', steps: ['Add a second person who can respond.', 'Agree who acts first at night.', 'Keep emergency numbers where everyone can see them.']),
        ]),
        HubSection('Look after yourself', 'Caring is tiring too', [
          HubItem(icon: Icons.groups_rounded, title: 'Share the load', subtitle: 'You do not have to do it all', tag: 'For you', meta: 'This week', steps: ['Ask one person to take a night.', 'Write down what helps so others can step in.']),
          HubItem(icon: Icons.free_breakfast_rounded, title: 'Short breaks', subtitle: 'Ten minutes just for you', tag: 'For you', meta: '10 min', steps: ['Step outside or make a warm drink.', 'No phone, no tasks.']),
          HubItem(icon: Icons.bedtime_rounded, title: 'Sleep while they sleep', subtitle: 'Protect your own rest', tag: 'For you', meta: 'Tonight', steps: ['Set alerts to critical-only overnight.', 'Let the app watch so you can rest.']),
        ], layout: HubLayout.carousel),
      ],
    ),

    // ───────────────────────── Baby & Parent
    'baby': ModeContent(
      greeting: 'Calm nights for the whole family',
      headline: 'Games, stories and tips for bedtime with your little one.',
      motif: MotifStyle.rise,
      icons: [Icons.child_care_rounded, Icons.star_rounded, Icons.cloud_rounded, Icons.toys_rounded, Icons.favorite_rounded, Icons.auto_awesome_rounded],
      sections: [
        HubSection('Bedtime stories', 'Original stories to read in a soft voice', [
          HubItem(
            icon: Icons.nights_stay_rounded,
            title: "The Moon Who Couldn't Sleep",
            subtitle: 'A gentle story about breathing slowly',
            tag: 'Story',
            meta: '3 min',
            ages: [1, 2],
            challenges: ['settle', 'anxious'],
            cta: 'Finished reading',
            paragraphs: [
              'High above the sleepy town, the Moon was wide awake. Every night she watched everyone yawn and curl up, and every night she wondered, "Why can\'t I sleep?"',
              'A small cloud floated by. "Maybe you are shining too brightly," said the cloud. "Let me tuck my soft edge around you." The cloud drifted close, and the Moon\'s light turned gentle and golden.',
              'The wind hummed a slow song. The stars blinked out, one by one, like tiny lamps going to bed. "Breathe in," whispered the wind, "and breathe out." The Moon breathed in... and out...',
              'Far below, a little child was breathing in and out too, just like the Moon. In... and out. In... and out. And the Moon, wrapped in her cloud, closed her eyes at last. Goodnight, Moon. Goodnight, little one.',
            ],
          ),
          HubItem(
            icon: Icons.pets_rounded,
            title: "Little Bear's Cozy Cave",
            subtitle: 'For the very smallest listeners',
            tag: 'Story',
            meta: '2 min',
            ages: [0, 1],
            challenges: ['wake', 'settle'],
            cta: 'Finished reading',
            paragraphs: [
              'Little Bear had a cozy cave. It was warm. It was quiet. It was just right.',
              'First, Little Bear yawned a big, slow yawn. Aaaah. Then he fluffed up his leafy bed. Pat, pat, pat.',
              'Mama Bear hummed a soft song, hmm, hmm, hmm. The wind outside went whoosh, and the snow went hush.',
              'Little Bear snuggled in. His paws were warm. His nose was warm. His eyes got heavy, heavy, heavy. Goodnight, Little Bear.',
            ],
          ),
          HubItem(
            icon: Icons.sailing_rounded,
            title: 'The Cloud Boat',
            subtitle: 'A dreamy trip for bigger kids',
            tag: 'Story',
            meta: '4 min',
            ages: [2],
            challenges: ['settle'],
            cta: 'Finished reading',
            paragraphs: [
              'When the lamp went dim, a little white boat made of cloud floated up to the window. "Climb aboard," it said, "the sky is calm tonight."',
              'The child stepped in and the boat rose, soft as a feather. Below them the houses looked like tiny lanterns, each one glowing, each one safe.',
              '"Let us count the stars," said the boat. "One, for the star that winks. Two, for the star that hums. Three, for the star that sleeps."',
              'The boat sailed slowly, slowly, over the quiet hills. By the time they counted ten, the child\'s eyes were closed, and the boat carried them home on a breath of wind.',
            ],
          ),
          HubItem(
            icon: Icons.lightbulb_rounded,
            title: 'Pip and the Brave Light',
            subtitle: 'For night-time worries',
            tag: 'Story',
            meta: '3 min',
            ages: [1, 2],
            challenges: ['fears', 'anxious'],
            cta: 'Finished reading',
            paragraphs: [
              'Pip the firefly was small, but her light was brave. Every night she visited sleepy children to check on their rooms.',
              'One night she found a child staring at a big, scary shape in the corner. "What is that?" the child whispered.',
              'Pip flew closer and glowed a little brighter. The scary shape was only a coat on a chair, with its sleeves hanging down like two tired arms.',
              '"See?" said Pip. "Shadows are just light taking a nap." The child smiled, and Pip dimmed her light to a soft glow and stayed until the child was fast asleep.',
            ],
          ),
          HubItem(
            icon: Icons.nightlight_round,
            title: "Baby Owl's Night Song",
            subtitle: 'A short lullaby story',
            tag: 'Story',
            meta: '2 min',
            ages: [0],
            challenges: ['wake', 'settle'],
            cta: 'Finished reading',
            paragraphs: [
              'Baby Owl woke up in the middle of the night. Hoo? Hoo?',
              'Mama Owl fluttered close. "I am here," she whispered. "The trees are sleeping. The stars are sleeping. It is time to sleep again."',
              'She sang a tiny song, soft as feathers. Hoo, hoo, hoo. Baby Owl tucked his head under his wing and sighed. Goodnight, Baby Owl.',
            ],
          ),
        ], layout: HubLayout.carousel, kind: 'stories'),
        HubSection('Calm-down games', 'Play together before the lights go out', [
          HubItem(
            icon: Icons.pets_rounded,
            title: 'Breathing Bunny',
            subtitle: 'Turn deep breaths into a game',
            tag: 'Calm-down game',
            meta: '3 min',
            ages: [1, 2],
            challenges: ['settle', 'anxious'],
            intro: 'Slow breathing is easy to teach when it is a game.',
            steps: ['Sit together and wiggle your bunny noses.', 'Sniff in slowly for 3 counts, like smelling a carrot flower.', 'Blow out slowly for 4 counts, like cooling soup.', 'Do 5 bunny breaths, then let the bunny fall asleep on your lap.'],
            cta: 'We played!',
          ),
          HubItem(
            icon: Icons.self_improvement_rounded,
            title: 'Sleepy Animal Stretch',
            subtitle: 'Stretch away the busy day',
            tag: 'Calm-down game',
            meta: '5 min',
            ages: [1, 2],
            challenges: ['settle'],
            steps: ['Stretch up tall like a giraffe, then flop down.', 'Arch your back like a cat, then curl up.', 'Tuck in like a turtle for 5 slow breaths.', 'Melt into the floor like a sleepy sloth.'],
            cta: 'We played!',
          ),
          HubItem(
            icon: Icons.auto_awesome_rounded,
            title: 'Star Whisper',
            subtitle: 'A hush-hush counting game',
            tag: 'Quiet game',
            meta: '5 min',
            ages: [1, 2],
            challenges: ['settle', 'anxious'],
            steps: ['Dim the room and point a small torch at the ceiling.', 'Take turns whispering a star name you make up.', 'Count the stars in a softer voice each time.', 'Switch off the torch when the whispers are barely there.'],
            cta: 'We played!',
          ),
          HubItem(
            icon: Icons.lightbulb_rounded,
            title: 'Shadow Puppets',
            subtitle: 'Make shadows friendly',
            tag: 'Quiet game',
            meta: '5 min',
            ages: [1, 2],
            challenges: ['settle', 'fears'],
            steps: ['Use a lamp or torch against a blank wall.', 'Make a slow bird and a sleepy rabbit with your hands.', 'Let your child choose a shadow and give it a gentle name.', 'Say goodnight to each shadow and switch off the lamp.'],
            cta: 'We played!',
          ),
          HubItem(
            icon: Icons.child_care_rounded,
            title: 'Peekaboo Lullaby',
            subtitle: 'Slow, soft and sweet',
            tag: 'Baby game',
            meta: '3 min',
            ages: [0],
            challenges: ['settle', 'wake'],
            steps: ['Hum a slow tune in a low voice.', 'Hide your face behind a soft cloth and say "peek..."', 'Reveal slowly with a smile. Go slower every round.', 'Finish with a gentle kiss and lights low.'],
            cta: 'We played!',
          ),
          HubItem(
            icon: Icons.music_note_rounded,
            title: 'Gentle Rocking Count',
            subtitle: 'For restless little ones',
            tag: 'Baby game',
            meta: '5 min',
            ages: [0],
            challenges: ['wake', 'settle'],
            steps: ['Hold your baby close and sway slowly.', 'Match your breathing to the rhythm.', 'Whisper counts up to ten, then start again, softer.', 'Lay your baby down drowsy but awake.'],
            cta: 'We played!',
          ),
          HubItem(
            icon: Icons.shield_rounded,
            title: 'Brave Mist',
            subtitle: 'A pretend spray for scary corners',
            tag: 'Brave game',
            meta: '10 min',
            ages: [1, 2],
            challenges: ['fears', 'anxious'],
            intro: 'Just water and a hand-drawn label. No scents needed.',
            steps: ['Fill a small spray bottle with plain water.', 'Let your child draw the label and name it Brave Mist.', 'Spray the corners together and say goodnight to the monsters.', 'Let your child hold the bottle at bedtime.'],
            cta: 'We played!',
          ),
          HubItem(
            icon: Icons.toys_rounded,
            title: 'Teddy Check-up',
            subtitle: 'Your child cares for a favourite toy',
            tag: 'Cuddle game',
            meta: '5 min',
            ages: [1],
            challenges: ['anxious', 'wake'],
            steps: ['Let your child be the doctor and listen to teddy\'s heart.', 'Tuck teddy in with a blanket.', 'Tell teddy it is safe and time to sleep.', 'Teddy stays on guard all night.'],
            cta: 'We played!',
          ),
          HubItem(
            icon: Icons.draw_rounded,
            title: 'Dream Draw',
            subtitle: 'Draw the worry, then make it silly',
            tag: 'Brave game',
            meta: '10 min',
            ages: [2],
            challenges: ['fears', 'anxious'],
            steps: ['Ask your child to draw the scary thing.', 'Give it a silly name and silly shoes.', 'Fold the drawing and put it in a "worry box" outside the bedroom.'],
            cta: 'We played!',
          ),
        ], layout: HubLayout.carousel),
        HubSection('Parent playbook', 'Calm, practical help for tough nights', [
          HubItem(
            icon: Icons.timelapse_rounded,
            title: 'A 20-minute bedtime routine',
            subtitle: 'The same steps, every night',
            tag: 'Routine',
            meta: '20 min',
            intro: 'Predictable steps help children feel safe and ready to sleep.',
            steps: ['Warm bath or wash (5–10 minutes).', 'Pyjamas and dim the lights.', 'A story or quiet song (5–10 minutes).', 'Cuddle, say goodnight, lights out.'],
          ),
          HubItem(
            icon: Icons.bed_rounded,
            title: 'When bedtime turns into a battle',
            subtitle: 'Stay calm, stay consistent',
            tag: "Won't settle",
            meta: '3 min read',
            ages: [1, 2],
            challenges: ['settle'],
            steps: ['Give two small choices (which pyjamas, which story).', 'Warn them 10 minutes before the routine starts.', 'Repeat the same calm words each time you walk them back.', 'Praise any small step in the morning.'],
          ),
          HubItem(
            icon: Icons.alarm_rounded,
            title: 'Handling night wakings',
            subtitle: 'Short, quiet and boring',
            tag: 'Night wakings',
            meta: '3 min read',
            challenges: ['wake'],
            steps: ['Keep the lights low and your voice soft.', 'Check needs first: hunger, nappy, temperature.', 'Comfort briefly, then leave when they are calm.', 'Respond the same way every time.'],
          ),
          HubItem(
            icon: Icons.psychology_rounded,
            title: 'After a nightmare',
            subtitle: 'Comfort first, talk later',
            tag: 'Nightmares',
            meta: '3 min read',
            ages: [1, 2],
            challenges: ['fears'],
            steps: ['Go to them quickly and hold them close.', 'Use simple words: "You are safe. I am here."', 'Look around the room together if they want to.', 'Talk or draw about it the next morning.'],
          ),
          HubItem(
            icon: Icons.favorite_rounded,
            title: 'Clingy at bedtime',
            subtitle: 'Build a goodbye ritual',
            tag: 'Clingy at bedtime',
            meta: '3 min read',
            ages: [1, 2],
            challenges: ['anxious'],
            steps: ['Create a short goodbye ritual: a hug, a phrase, a kiss.', 'Promise a quick check-in, then do it.', 'Offer a comfort toy or blanket.', 'Stay calm; your calm helps them calm down.'],
          ),
          HubItem(
            icon: Icons.health_and_safety_rounded,
            title: 'Safe sleep basics',
            subtitle: 'For babies under one',
            tag: 'Safety',
            meta: '2 min read',
            ages: [0],
            intro: 'General guidance. Always follow your pediatrician\'s advice.',
            steps: ['Place your baby on their back to sleep.', 'Use a firm, flat mattress with a fitted sheet.', 'Keep the cot free of pillows, bumpers and loose blankets.', 'Keep the room comfortably cool.'],
          ),
          HubItem(
            icon: Icons.spa_rounded,
            title: 'Your own rest',
            subtitle: 'You matter too',
            tag: 'For you',
            meta: '2 min read',
            intro: 'A rested parent is a calmer parent.',
            steps: ['Trade night duty with a partner or helper.', 'Rest when your child rests, even for 20 minutes.', 'Ask for help sooner rather than later.', 'Talk to your doctor if tiredness feels overwhelming.'],
          ),
        ]),
      ],
    ),
  };
}
