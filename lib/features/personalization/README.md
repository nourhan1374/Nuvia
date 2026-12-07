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
| Student | exams & deadlines, regularity, pre-exam nights, screens/caffeine vs sleep | MR04–MR07 |
| Athlete | training log, recovery estimate, training vs next night | MR08–MR10 |
| Shift Worker | rota, sleep windows, baselines per shift type, day sleep & naps | MR11–MR14 |
| Travel & Jet Lag | trip, gradual plan, return progress, travel nights out of baseline | MR15–MR18 |
| Couple | partner profile & side, per-side results, disturbances, privacy | MR19–MR22 |
| Elderly | bed exits & duration, caregiver notice, unusual activity, notification hours | MR23–MR26, CR02 |
| Baby & Parent | safety notice, child-bed checklist, child metrics, parent notices, parent's sleep | MR27–MR30, CR04 |
| Caretaker | limited summary per person (no vitals) | CR01–CR03 |
| Standard | weekly sleep balance, best bedtime | — (not in SRS) |

Every mode also changes the headline stats, the recommendations (shown in
the mode space, Modes tab and AI insights) and its alert sensitivity (SR18).

**Demo data, clearly labelled in the UI:** the partner's side, the child's
nights and the Caretaker dependents come from `MockRepository` until the
backend provides them. Notifications are shown as "would notify / held",
because push delivery needs the backend.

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
