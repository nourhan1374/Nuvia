# Module 4 · Personalization

Sleep program, schedule, nightly routine and the 10 personalization modes.

## Screens and routes

| Route | Screen | What it does |
|---|---|---|
| `/modes` (tab) | `modes_screen.dart` | Active mode, suggestion, this week (calendar + "keeping to plan"), schedule editor and tonight's routine |
| `/modes/change` | `change_mode_screen.dart` | Switch to another mode after sign-up (opened from Profile, the Modes tab and "Change mode" in a mode space). Confirms, then saves through `PersonalizationController.switchTo` |
| `/modes/:id` | `mode_detail_screen.dart` | Preview one mode: what changes, goal, schedule, mode settings, people & permissions; **Activate** / **Save changes** |
| `/hub/:id` | `hub/mode_hub_screen.dart` | The mode's own themed space (stats, stories, games, tips) |

The router (`core/navigation/app_router.dart`) imports these four files.
Keep them at these paths.

`/modes/change`, `/modes/:id` and `/hub/:id` are full-screen routes outside the
tab shell, because Profile and a mode space (pages above the shell) open them.
Don't move them under the `/modes` tab route: pushing a shell route from a page
above the shell crashes with `'!keyReservation.contains(key)'`.

## Folder structure

```
personalization/
├── modes_screen.dart          # Modes tab
├── change_mode_screen.dart    # Pick a different mode
├── mode_detail_screen.dart    # One mode's settings
├── hub/                       # Mode spaces
│   ├── mode_hub_screen.dart
│   ├── mode_content.dart      # Static content per mode (stories, tips…)
│   ├── mode_motif.dart        # Animated header icons
│   ├── mode_stats.dart        # Three headline numbers per mode
│   └── widgets/               # Hub cards + item bottom sheet
├── state/
│   ├── personalization_models.dart     # ModePreferences, SleepRoutine, CareContact
│   └── personalization_providers.dart  # Riverpod providers + PersonalizationController
├── logic/                     # Pure Dart, unit-tested
│   ├── schedule_math.dart     # Windows, wind-down, bedtime deviation, insights
│   └── mode_recommender.dart  # "Suggested for you"
└── widgets/                   # UI pieces used by the screens above
```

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

## Connecting the backend

All state lives in memory, the same as the rest of the app. To persist it,
load and save in the notifiers (`ModePreferencesNotifier`,
`SleepRoutineNotifier`, `CareContactsNotifier`) and in
`PersonalizationController.activate`, through `ApiClient`. The screens don't
need to change.

## Tests

```bash
flutter test test/personalization_test.dart
```

Covers schedule math (midnight wrap, suggested bedtime, deviation), insights,
mode suggestions, per-mode preferences, routine times and care contacts.

## Safety notes

- Care modes never share data until the invited person accepts.
- Suggestions only open a mode; the user always chooses to activate it.
- Switching modes changes only the active mode and its goal. Sleep history,
  devices, profile, schedule, routine, care contacts and each mode's saved
  settings are kept.
- Baby & Parent shows a safe-sleep note. NUVIA does not monitor infants.
