import 'package:material_ui/material_ui.dart';

import 'content/athlete_content.dart';
import 'content/baby_content.dart';
import 'content/caretaker_content.dart';
import 'content/couple_content.dart';
import 'content/elderly_content.dart';
import 'content/shift_content.dart';
import 'content/standard_content.dart';
import 'content/student_content.dart';
import 'content/travel_content.dart';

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
  final String kind; // e.g. 'stories'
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

  // Each mode's content lives in content/<mode>_content.dart.
  static const _all = <String, ModeContent>{
    'standard': standardContent,
    'student': studentContent,
    'athlete': athleteContent,
    'shift': shiftContent,
    'travel': travelContent,
    'couple': coupleContent,
    'elderly': elderlyContent,
    'caretaker': caretakerContent,
    'baby': babyContent,
  };
}
