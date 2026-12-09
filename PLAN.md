# Personal habit and health tracker

## Product goal

Build a private, native iPhone app for personal use. It should help me see what I have done during the day, work toward daily, weekly, and monthly goals, and reflect on patterns in my habits, sleep, mood, and energy. An Apple Watch companion can follow when the iPhone workflow is established.

The product is in planning. We are building our own app. Apple Health is the agreed source for device measurements. Third-party app trials and direct integrations, including StressWatch, are outside the scope.

## Phase 1 — iPhone tracker and Apple Health history

- **Read Apple Health through HealthKit.** Import available historical steps, sleep, and workouts with permission. Refresh when the app opens and as new data becomes available. Apple Watch workouts, steps, and sleep should appear after syncing to Apple Health, without requiring a custom Watch app. Use read-only access. The available history and update timing depend on HealthKit and device sync.
- **Preserve history for later use.** Keep daily step totals, sleep intervals, and workout type, start/end time, duration, and indoor/outdoor metadata when available. Preserve enough source information to reconcile imported changes and deletions. Show unknown workout setting when metadata is missing. Allow a manual treadmill label when the user can confirm it.
- **Log other activities in our app.** Support editable, dated entries for supplements, meditation, yoga and exercise that weren't recorded in Apple Health, outdoor walks and treadmill sessions, journaling, protein shakes and bars, chia water and other drinks, showers, and other custom routines. Include simple mood, energy, and felt-stress check-ins with optional notes or life-event tags. Alcohol and other substance use get private entries with optional amount, unit, and context. An explicit zero and an unlogged day mean different things.
- **Track goals prospectively.** Support daily, weekly, and monthly goals. Goals created after initial setup count activity on or after their start date. The original goals and starter examples are applied to available past records once. Older imported workouts and measurements are available as history. An eligible Watch workout after the start date can count automatically. Provide a way to reconcile a manually logged workout with a later import so it counts once.
- **Keep the first workflow small.** The five icon tabs are Daily, Activities, Goals, Settings, and History. Daily defaults to today and shows applicable goals, their progress, and what remains. Manual entries are made against a chosen goal. Activities owns the editable activity catalog, icons, and suggested quantities. Goals owns recurring targets. Settings owns Apple Health access. History owns the month calendar and selected-day details. Proposed technical direction is SwiftUI with protected local storage, no account or backend, and manual logging available offline. Keep sensitive details out of notification previews by default.

### Phase 1 acceptance criteria

1. With Apple Health permission, past steps, sleep, and workouts are available and a newly recorded Watch workout appears after Apple Health sync and app refresh.
2. Historical activity adds progress only to goals included in the one-time initial history setup. New goals exclude activity from before their start day. Daily, weekly, and monthly totals reflect eligible entries across period boundaries.
3. Repeated imports do not duplicate progress. Updated or deleted Health records are reconciled. A manually logged and later imported copy of the same workout can be linked.
4. Manual entries can be added and corrected offline. Missing Health data is shown as unavailable, without implying zero steps or zero sleep.
5. Verify with synthetic data and then on the user's iPhone and paired Watch. Confirm device OS compatibility, Xcode signing, HealthKit access, and history availability before committing to implementation details.

## First experience — Today

Open Daily to see the goals that apply to the selected date. Each card combines the recorded amount, target, and remaining amount. Apple Health supplies steps, sleep, and workouts to applicable goals. Tap a measured goal row to log or correct an amount. Tap a checklist routine to mark it done without entering a quantity.

Proposed visual direction is pale lavender, deep plum text, muted green for progress, and a small amber accent. Use rounded system type for the date and standard system type for labels and controls. Keep the page in one column with open spacing. A small illustrated activity mark appears when you log a habit, with optional motion and haptics. Reuse those marks in the future calendar so the symbols are already familiar. Show quiet, specific progress and let a missed day pass without a warning or a broken-streak prompt. Use text and icons alongside color, and test with Dynamic Type, VoiceOver, and Reduce Motion.

See [PROGRESS.md](PROGRESS.md) for delivery order, verification criteria, and the commit and PR workflow.

## Phase 2 — period tracking

Defer the design to Phase 2. Decide then whether to read existing Apple Health period records, support direct entry, or both, and how to view period days alongside mood, energy, sleep, and activity.

## Calendar and later Apple Watch companion

- **Calendar.** Show daily icons for activities such as yoga, meditation, and alcohol, with details on tap. Use imported history and the app's own logs. Let the user choose which activities they're aiming to do more often, limit, or simply observe. Blank manual history means no entry. The month grid shows marks for manually logged activities and imported workouts. Tap a day to open activity details, including workout duration and associated walk steps when available. Sleep and step totals stay on goal cards.
- **Watch companion.** Consider quick logging and glanceable goal progress after observing which actions are useful away from the phone. The Watch's existing recording workflow already feeds Phase 1 through Apple Health.
- **Open design decisions.** Review which comparisons are useful once there is enough data. Decide how to protect and restore manual records before relying on the app as the only copy.

## Resume in a fresh session

Open this project folder and paste:

> Read PLAN.md and PROGRESS.md to resume the habit tracker. Check the current branch and the last verified milestone before starting the next feature. Use Apple Health read-only for steps, sleep, and workouts. New goals count from their start day forward. The initial goals and examples also show available past progress. Keep period tracking in Phase 2.
