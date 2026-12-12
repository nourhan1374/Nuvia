# Module 4 · Personalization

Sleep program, schedule, nightly routine and the 9 personalization modes
(8 user modes + Doctor). Standard mode was removed (not one of the SRS modes).

## Screens and routes

| Route | Screen | What it does |
|---|---|---|
| `/modes` (tab) | `modes_screen.dart` | Active mode, suggestion, this week (calendar, "keeping to plan", sleep balance), schedule editor, tonight's routine and sleep basics |
| `/modes/change` | `change_mode_screen.dart` | Switch to another mode after sign-up (opened from Profile, the Modes tab and "Change mode" in a mode space). Confirms, then saves through `PersonalizationController.switchTo` |
| `/modes/:id` | `mode_detail_screen.dart` | Preview one mode: what changes, goal, schedule, mode settings, people & permissions; **Activate** / **Save changes** |
| `/hub/:id` | `hub/mode_hub_screen.dart` | The mode's own themed space (stats, tools, then compact tips & stories) |

The router (`core/navigation/app_router.dart`) imports these four files.
Keep them at these paths.

`/modes/change`, `/modes/:id` and `/hub/:id` are full-screen routes outside the
tab shell, because Profile and a mode space (pages above the shell) open them.
Don't move them under the `/modes` tab route: pushing a shell route from a page
above the shell crashes with `'!keyReservation.contains(key)'`.

## Folder structure

Split by layer, then by mode. Each mode's code lives in a file named after it
in every layer, so "where is the Athlete planner?" always has the same answer:
`logic/modes/athlete.dart`, `state/providers/athlete_providers.dart`,
`widgets/programs/athlete_panel.dart`, `hub/content/athlete_content.dart`.

```
personalization/
├── modes_screen.dart              # Modes tab
├── change_mode_screen.dart        # Pick a different mode
├── mode_detail_screen.dart        # One mode's settings
├── hub/                           # Mode spaces
│   ├── mode_hub_screen.dart
│   ├── mode_content.dart          # Content classes + lookup
│   ├── content/<mode>_content.dart  # Each mode's stories, games, tips
│   ├── mode_motif.dart, story_voice.dart
│   └── widgets/                   # Hub cards + item bottom sheet
├── logic/                         # Pure Dart, unit-tested
│   ├── mode_insights.dart         # Index: exports everything below
│   ├── baseline.dart              # Personal baseline, alert sensitivity
│   ├── weekly.dart                # 7-day chart helpers
│   ├── modes/<mode>.dart          # Each mode's analysis + event_suggestion.dart
│   ├── schedule_math.dart, mode_recommender.dart
├── state/
│   ├── personalization_models.dart     # ModePreferences, SleepRoutine, CareContact
│   ├── personalization_providers.dart  # Core providers + PersonalizationController
│   ├── personalization_sync.dart       # Saves everything per account
│   ├── mode_programs.dart              # Index of programs/
│   ├── programs/<mode>_program.dart    # What each mode stores
│   ├── mode_insight_providers.dart     # Index of providers/
│   └── providers/                      # shared, <mode>_providers, recommendations, mode_stats
├── reminders/                     # Local phone reminders (planner, scheduler, sync)
└── widgets/
    ├── programs/<mode>_panel.dart # Each mode's tools in its space
    └── …                          # Shared cards (routine, schedule, suggestions…)
```

The three index files (`logic/mode_insights.dart`, `state/mode_programs.dart`,
`state/mode_insight_providers.dart`) only re-export, so other modules keep one
import each.

## State

Shared values stay in `core/api/providers.dart`, because Home, Profile and
Register read them too: `modesProvider`, `activeModeIdProvider`,
`activeModeProvider`, `sleepGoalProvider`, `scheduleProvider`,
`alarmOnProvider` and `bedtimeReminderOnProvider`.

State that only this module uses is in `state/personalization_providers.dart`:

| Provider | Holds |
|---|---|
| `modePreferencesProvider` | Goal + settings saved **per mode**, so switching back restores them |
| `sleepRoutineProvider` | Auto-track, smart wake (+ window), quiet hours, wind-down lead time |
| `windDownStartProvider`, `smartWakeStartProvider` | Times worked out from the schedule and routine |
| `scheduleInsightProvider` | Last 7 nights compared with the plan |
| `modeSuggestionProvider` | A mode that may fit better (age or daytime sleep) |
| `careContactsProvider` | People linked to Elderly, Baby & Parent and Caretaker modes |
| `personalizationControllerProvider` | `activate`, `switchTo`, `setSchedule`. Use these instead of writing the shared providers directly. Mode changes go through `AuthService.setMode`, so they are saved on the signed-in account and the Doctor rule applies |

## Persistence and user isolation

`state/personalization_sync.dart` keeps every setting with the signed-in
account (device storage, key `personalization_v1:<email>`): per-mode goals and
toggles, schedule, routine, alarm, bedtime reminder, linked people and every
mode program. Sign-in loads that account; sign-out returns everything to
defaults; deleting an account removes its settings. The active mode and goal
are still stored by `AuthService`.

To connect the backend, replace `_read` / `_write` in `PersonalizationSync`
with `ApiClient` calls. Screens and providers don't change.

## Mode tools (SRS mode requirements)

| Mode | Panel | SRS |
|---|---|---|
| Student | exam calendar (add/edit/remove), caffeine & water log, pre-exam nights, regularity, screens/caffeine vs sleep | MR04–MR07 |
| Athlete | recovery ring with factor bars, 3-day planner, training & recovery chart (7/14 days), editable training log (+ removable sample sessions) | MR08–MR10 |
| Shift Worker | 2-week rota calendar, sleep-window timeline, sleep log with corrections, baselines table (no tips) | MR11–MR14 |
| Travel & Jet Lag | trip pass, one-line health tip, body-clock plan table, return progress + 7-day bars, trips table (past trips kept out of baseline) | MR15–MR18 |
| Couple | bed diagram (sides, swap, partner add/edit/remove), both sides night by night (7/14), woken-by-the-other-side per night, privacy (no tips) | MR19–MR22 |
| Elderly | night picker, night line + exits table, week chart, family notices per night, compared-with-usual table, one simple tip | MR23–MR26, CR02 |
| Baby & Parent | safety notice, one child profile (the only age selector), child's nights vs age range, notices per night, parent's week (no tip cards; stories & games kept) | MR27–MR30, CR04 |
| Caretaker | limited summary per person (no vitals) | CR01–CR03 |

Every mode also changes the headline stats, the recommendations (shown in
the mode space, Modes tab and AI insights) and its alert sensitivity (SR18).

**Demo data, clearly labelled in the UI:** the partner's side, the child's
nights and the Caretaker dependents come from `MockRepository` until the
backend provides them. Notifications are shown as "would notify / held",
because push delivery needs the backend.

## Removed: Standard mode

Standard was not one of the SRS modes, so it is no longer selectable.

- `kDefaultModeId` (`core/api/providers.dart`) is the mode before sign-in.
  `knownModeId` moves accounts saved with `standard` to it.
- Its weekly sleep balance (sleep debt and best bedtime, with "Use as my
  bedtime") is now `logic/sleep_balance.dart`, which every mode uses. It shows
  in the Modes tab (`widgets/sleep_balance_card.dart`), and a clear sleep debt
  adds one recommendation in any mode about the user's own sleep.
- Its general wind-down tips are now "Sleep basics" in the Modes tab
  (`hub/content/basics_content.dart`).
- The alert level for modes without a special one is now called "Balanced"
  (`AlertSensitivity.balanced`), so it isn't confused with the old mode.

## Tips & tricks

Every mode space shows its tips, how-tos and stories as compact cards
(`hub/widgets/hub_tips.dart`). Each card stays collapsed until it's opened, and
a tip opens in place to show its steps. Only stories still open the
read-aloud sheet (`hub_item_sheet.dart`). `HubSection.layout` is no longer
used for display.

## Student mode

- **Exam schedule** (`widgets/programs/student_exam_calendar.dart`): a month
  calendar drawn from the saved exams. Dots mark exams and deadlines, several
  on one day are grouped, tapping a day lists that day's entries (tap one to
  edit, × to remove with Undo), and "Coming up" lists the next four.
- **Caffeine & water** (`widgets/programs/student_intake_table.dart`): +/− for
  today and a 7- or 14-day table. Tap a day to fill it in, edit it or clear it.
  It is saved as `ModePrograms.intake` (one `IntakeDay` per day). The caffeine
  logged here takes the diary's place in the caffeine-vs-sleep comparison
  (MR07) for that day.
- The cards based on sleep history carry a "Demo nights" badge while
  `useMockData` is on.

## Athlete mode

`widgets/programs/athlete_panel.dart`, top to bottom:

- **Recovery:** a ring with last night's estimate, the change since the night
  before, today's suggested level and a bar for each factor (+ helped,
  − held it back).
- **Training planner:** three day tiles. Tap one to see why and change its
  level (saved per account). "Log today's session" opens the log sheet at the
  planned intensity.
- **Training & recovery:** daily load as bars, coloured by the hardest session,
  and the next night's recovery as a line, over 7 or 14 days. Tap a day for
  its details. Also shows this week's load against a usual week, and recovery
  after hard days compared with light or rest days.
- **Training log:** a table you can edit. Tap a row to change its date, type,
  duration or intensity, or to remove it (with Undo). "Try with sample
  sessions" adds 9 sample sessions, marked "(sample)" and removable in one
  tap (`TrainingSession.demo`).

## Shift Worker and Travel & Jet Lag

**Shift Worker** (`shift_panel.dart`): the rota is a two-week calendar.
- Tap a day to pick day, evening, night, off or no shift. Browse with ‹ ›,
  fill the range from a pattern, or clear it (with Undo).
- Sleep windows for the next three shifts sit on a 24-hour timeline (shift,
  sleep, optional nap). Tap a row for its note.
- The sleep log is a table where you tap a type to correct it.
- Baselines per kind of sleep are a table. They regroup when the rota or a
  correction changes.
- There are no tips.

**Travel & Jet Lag** (`travel_panel.dart`):
- **Trip card:** styled like a boarding pass, with status from the dates. It
  has Edit, Remove (with Undo) and, after the trip, "Next trip", which moves
  it to past trips.
- **Health tip:** one line that depends on the trip phase. The arrow shows the
  next tip.
- **Body-clock plan:** a table of bed and wake times per day, with tonight's
  step on top.
- **Back to your usual sleep:** progress plus 7 small daily bars.
- **Trips table:** the current and past trips (`ModePrograms.pastTrips`). Past
  trips can be removed with Undo, and their nights stay out of the baseline too.

## Couple, Elderly and Baby & Parent

- **Couple** (`couple_panel.dart`):
  - A bed seen from above: tap your partner's half to edit, "Swap sides" to
    change sides. Removing the partner has Undo.
  - "Side by side" is a 7- or 14-night table of both sides; the partner's
    column stays locked until they share.
  - "Woken by the other side" shows a percentage and a per-night table
    (`disturbanceNightsProvider`).
  - Privacy has two switches. No tips.
- **Elderly** (`elderly_panel.dart`):
  - Pick a night at the top. That night is drawn as a line with each time out
    of bed and listed in a table in large type.
  - The week chart stays.
  - "Telling your family" shows the caregivers, the limit and hours, and the
    notices for the picked night (`elderlyNoticesForNightProvider`).
  - "Compared with usual" is a table.
  - One simple tip line replaces the tip cards.
- **Baby & Parent** (`baby_panel.dart`):
  - The child's age is set in one place only, the child profile card
    (`BabyPlan.ageBand`). The stories and games filter in the mode space, and
    the recommended-sleep range (`recommendedSleepHours`), both read that same
    value.
  - The child's nights form a table: tap one to see its range bar and its
    notices (`babyNoticesForNightProvider`).
  - The parent's own wake-ups show as 7 small bars.
  - The "Parent playbook" tips were removed; the bedtime stories (read aloud)
    and games stay.

## Tests

```bash
flutter test test/personalization/
```

Covers (`test/personalization/`): schedule math (midnight wrap, suggested bedtime, deviation), insights,
mode suggestions, per-mode preferences, routine times and care contacts.

## Safety notes

- Care modes never share data until the invited person accepts.
- Suggestions only open a mode; the user always chooses to activate it.
- Switching modes changes only the active mode and its goal. Sleep history,
  devices, profile, schedule, routine, care contacts and each mode's saved
  settings are kept.
- Baby & Parent monitors a child only on their own bed with a child-sized
  topper (checklist must be completed) and always shows the MR30 notice: not a
  medical or infant safety device, does not prevent SIDS.
- Caregivers (Elderly, Caretaker) see a summary only — occupancy, bed exits and
  alerts — never vitals (CR03).
