# Project progress

The [product plan](PLAN.md) records scope and decisions. This tracker records delivery order, status, and verification. Update the relevant row when work starts, a blocker appears, or a PR merges. Add the PR link and actual verification results as they become available. Keep personal health records out of this file, commits, and PR screenshots.

| Milestone | Status | Acceptance and verification |
| --- | --- | --- |
| Plan and delivery tracker | Ready for review | Phase 1 scope, first experience, and PR sequence recorded. |
| 1. Native app foundation and Today | Merged (#1, #2) | Launch on iPhone. Create a habit, log it in one tap from Today, undo it, and reopen the app with the correct state. Review with synthetic data on small screens, with large text, VoiceOver, and Reduce Motion. |
| 2. Apple Health history and refresh | On main | Read steps, sleep, and workouts on the owner's phone. Verify available history, a newly synced Watch workout, missing data, and duplicate-free refreshes. |
| 3. Daily, weekly, and monthly goals | Merged (#3) | Verify period boundaries and start dates using synthetic cases. An eligible imported workout contributes once. |
| Daily, Activities, Goals, Settings, and History tabs | Merged (#4) | Use the dated Daily checklist, create or pin an activity, set a measured goal, manage Health access, and browse the icon calendar. |
| Goal-first Daily and activity details | Merged (#5) | Show goal progress on Daily, edit activities and icons, browse detailed activity history, and manage current Health access. |
| Activity icons, calendar marks, and Daily defaults | Merged | Update the activity catalog and shared header, keep one calendar mark per activity type, and apply the daily goal defaults once. |
| Initial goal history and more daily examples | Merged (#7) | Apply current goals and starter examples to dates before setup once. A new goal starts on its creation day. |
| Compact Daily, one-tap checklist, and date browsing | Merged (#8) | Toggle a routine directly, log a quantity from its measured row, browse nearby and older dates, and show records in History. |
| Life logging | Ready for review | Record occasional activities without goals, edit and undo dated entries, and review weekly and monthly totals. |
| 4. Check-ins and private logs | Planned | Save, edit, and delete mood, energy, stress, journal, and alcohol or other substance entries offline. Verify sensitive details stay out of notification previews. |
| 5. Review and Phase 1 polish | Planned | Review manual and imported activity together. Verify activity labels, empty and unavailable states, and the daily workflow on the owner's iPhone. |
| Phase 2. Period tracking | Deferred | Define scope and acceptance criteria when Phase 2 starts. |
| Watch companion | Deferred | Follow the agreed scope in the product plan. |

## Current verification

- Life logging passed 20 unit and 10 UI tests on the iPhone 17e simulator. Coverage includes repeated events, edits, explicit alcohol-free days, cross-period totals, and relaunch and removal. The signed app was updated in place and launched on the iPhone 17 Pro. Physical-device entry flows and VoiceOver remain unverified.

- Both Today UI tests passed on the iPhone 17 simulator and the physical iPhone 17 Pro. They cover pinning, logging, undo, light mode by default, switching themes, and persistence across relaunches. The full accessibility review remains open.

- For Apple Health, four tests passed on both the iPhone 17e simulator and the physical iPhone 17 Pro. Coverage includes the opt-in entry point, overlapping sleep intervals, and the existing habit and theme flows. The owner confirmed historical steps, sleep, and an Apple Watch workout appeared on the physical iPhone. A newly synced Watch workout is still unverified.

- The recurring goals suite passed all nine tests on both the iPhone 17 simulator and the physical iPhone 17 Pro. It covers creation, progress, undo, relaunch, calendar resets, duplicate workout IDs, and a time zone change. Live workout-to-goal credit still needs a newly synced Watch workout.

- The five-tab navigation suite passed all twelve tests on the iPhone 17e simulator and physical iPhone 17 Pro. A simulator visual check covered light mode, dark mode, and the largest text size. The updated build was installed and launched on the physical iPhone.

- The goal-first revision passed all fifteen tests on the iPhone 17e simulator and the physical iPhone 17 Pro. Verified goal-linked entry persistence, activity editing, calendar details, legacy goal loading, daily totals, and entry dates across time zones. The iPhone build was launched. Daily cards were inspected visually with synthetic examples. Live per-workout step availability remains dependent on the workout data.

- Activity polish passed all nineteen tests on the iPhone 17e simulator and physical iPhone 17 Pro. Coverage includes the starter goal update, indoor/outdoor cycling classification, calendar mark deduplication, and the shared appearance control. The current build was installed and launched on the iPhone. All five tab headers were visually checked on the simulator.

- Initial goal history passed all twenty-one tests on the iPhone 17e simulator and physical iPhone 17 Pro. The tests verify that existing goals use synthetic past records, new goals remain prospective, examples do not duplicate existing goals, and removed examples stay removed. The updated build was installed and launched on the iPhone. Live earlier-day values remain for the owner to confirm.

- Compact Daily passed all twenty-four tests on the iPhone 17 simulator and physical iPhone 17 Pro, including direct measured entry, checklist toggle and relaunch, and historical amount preservation. Compact rows were visually reviewed in light, dark, and the largest text size. The updated app was launched on the physical iPhone.

- Date browsing and nighttime brushing passed all twenty-six tests on the iPhone 17e simulator and physical iPhone 17 Pro. Coverage includes week navigation, the Today shortcut, opening the month picker, and consolidating legacy brushing history. The date strip was also visually checked at standard and the largest text size on the iPhone 17 simulator. The updated app was launched on the physical iPhone.

## Apple Health behavior

- Apple Health remains the source of truth. The app reads the selected date on demand and rereads Today on foreground entry, on manual refresh, and about once a minute while open. Watch activity can appear after the Watch syncs to Apple Health.
- Connect Apple Health in Settings. Daily and History show data for their selected dates. Historical reads are limited to the data Apple Health makes available. Step totals use HealthKit statistics. Sleep is the union of asleep intervals from noon the previous day to noon on the selected date. That window can include a nap and totals can differ from Apple Health’s source-specific presentation.
- Workout rows preserve the source and HealthKit identifier within each snapshot. A workout without indoor/outdoor metadata is shown without a setting. Treadmill corrections and linking manual workouts are follow-up work.
- HealthKit reports empty results for some unreadable types. The app shows unavailable data, and the user can review access in Health.

## Recurring goals

- Create daily, weekly, or monthly targets in Goals. Progress uses the activity’s measured unit and available Apple Health data. Legacy completed-day goals keep their original counting. Calendar boundaries follow the device's calendar and week settings. New goals exclude activity before their start day. The one-time initial goal migration and starter examples include available earlier progress.
- Apple Health workouts are counted once per UUID. Manual habits and Apple Health workout goals each use one source. Combining a manually recorded workout with its imported counterpart is follow-up work. Activity goals support the catalog unit, while Health workout goals can count sessions or minutes. Health step goals use daily aggregates. Upper limits are a future goal type.

## Navigation and activity catalog

- Daily opens on today with compact goal progress and a one-tap checklist. Tap a measured goal to add, edit, or remove an entry for that goal. A manual step or sleep entry replaces that goal's total for the selected day. A manual workout entry adds a session or its minutes and can be removed if Apple Health later imports the same workout. The app does not write to Apple Health.
- Activities provides starter items and a shared editor for names, icons, and Checklist or Measured tracking. Measured activities also have units and suggested quantities. Imported units and units attached to previously logged activity quantities stay fixed to preserve their meaning. Pin controls were retired with the standalone Daily habit list.
- History uses the month grid for activity marks. A date opens a detail sheet with individual logs and workout durations, plus steps associated with a walk when readable. General step and sleep totals stay off the calendar. Settings shows whether Health access was requested, where to review it, and the appearance preference.

## Life logging

- Daily separates Apple Health goals, manual goals, and the checklist. Log activity opens a short list for the selected date. The Activities catalog groups existing routines and measurements alongside the new activities.
- Reading, knitting, and Master Mind use minutes. Optional suggestions start at 60 minutes weekly for each hobby and 10 minutes daily for classes. Bath counts soaks independently of the shower checklist. A dated entry contributes to all matching goals active on that date. Removing a goal leaves the log intact.
- Personal groups sex and alcohol behind a disclosure and omits their marks from the month grid. This is visual discretion only. The existing local file protection applies. Alcohol uses half increments of a [Canadian standard drink](https://www.ccsa.ca/sites/default/files/2025-05/CGAH-Standard-Drinks-Poster-en.pdf). Explicit alcohol-free days count as logged, and missing dates remain unknown. Neither personal activity has a minimum target.
- The weekly and monthly summaries run through the selected date. Choose the last day of a past period to review the entire period.

## Activity polish

- The starter catalog distinguishes a treadmill walk, outdoor walk, spin bike, and outdoor ride. Apple Health workouts without indoor/outdoor metadata retain their general walk or cycling category. Activities includes a larger icon picker, coffee, a protein-shake bottle, and separate morning and night supplement icons.
- Calendar cells show one mark per activity type. Their detail sheets retain individual sessions. Every tab has the same checkmark app mark and appearance toggle.
- New goals default to Daily. A one-time setup adds a once-a-day shower example if missing and changes the most recent weekly protein-shake goal to Daily with their targets and entries intact. Removing the example or editing the protein-shake cadence later takes precedence.

## Initial goal history

- One local migration extends current goals to earlier dates and offers daily examples for Steps, Sleep, Workout, and Meditation when the corresponding goal does not already exist. Existing targets, periods, and entries are preserved.
- Previous-day progress uses available HealthKit records or existing manual entries. The migration creates targets only. Goals created later start on their creation day, and examples removed after setup are not added again.

## Checklist and measured entries

- Checklists appear in Daily without numeric goals. The starter routines cover morning and night supplements, nighttime brushing, protein shake and bar, chia water, journaling, shower, and coffee. Tap to mark done or undo for the selected date.
- Legacy manual entries can supply the initial checked state. The checklist override preserves the underlying historical amounts. History presents checked routines as completed activities and retains earlier measurements in the day details.
- Measured rows show the recorded amount, target, and remaining progress together. Tap the row to edit its own dated entries. Existing numeric goals linked to checklist items remain available in Goals.

## Daily date browsing

- Daily groups measured rows under Auto tracking and lists one-tap routines under Checklist. The week strip highlights the selected date and marks today. Browse weeks, open the month calendar, or return to Today.
- Brush teeth at night is the single brushing row in Daily and Activities. An older brushing entry can supply its done state. Earlier measurements remain available in the History day details. The custom tooth glyph is selectable in the activity icon picker.

## Development setup

- Generate the local Xcode project with `xcodegen generate`, then open `HabitTracker.xcodeproj`. The project specification is `project.yml`. The generated project and local signing edits are ignored.
- Run the Today UI test from Xcode’s Test action or with `xcodebuild -project HabitTracker.xcodeproj -scheme HabitTracker -destination 'platform=iOS Simulator,name=iPhone 17e' -parallel-testing-enabled NO test`.
- For the first device run, select the HabitTracker app target and your development team in Signing & Capabilities, then run on the connected iPhone. For on-device UI tests, use the same team for the UI-test target as well.
- Once device signing works, verify Apple Health read permissions, historical data, and one newly synced Watch workout early. Compare a day's step total, a night's sleep, and available outdoor and treadmill workouts against Apple Health on the same dates.

## Branches, commits, and pull requests

Use one task branch and focused PR per independently reviewable feature. Start from the appropriate current base after inspecting status. Combine related implementation and tests in the same commit, and use additional commits when they represent meaningful, reviewable steps. If a feature depends on another PR, record the base and merge order. Before handoff, supply exact paths, a copy-ready commit message, and a PR draft with Summary, Changes, Tests, and Notes. The owner runs commits, pushes, and PR creation and merges.
