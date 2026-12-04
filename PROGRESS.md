# Project progress

The [product plan](PLAN.md) records scope and decisions. This tracker records delivery order, status, and verification. Update the relevant row when work starts, a blocker appears, or a PR merges. Add the PR link and actual verification results as they become available. Keep personal health records out of this file, commits, and PR screenshots.

| Milestone | Status | Acceptance and verification |
| --- | --- | --- |
| Plan and delivery tracker | Ready for review | Phase 1 scope, first experience, and PR sequence recorded. |
| 1. Native app foundation and Today | In review | Launch on iPhone. Create a habit, log it in one tap from Today, undo it, and reopen the app with the correct state. Review with synthetic data on small screens, with large text, VoiceOver, and Reduce Motion. |
| 2. Apple Health history and refresh | Planned | Read steps, sleep, and workouts on the owner's phone. Verify available history, a newly synced Watch workout, missing data, and duplicate-free refreshes. |
| 3. Daily, weekly, and monthly goals | Planned | Verify period boundaries and start dates using synthetic cases. An eligible imported workout contributes once. |
| 4. Check-ins and private logs | Planned | Save, edit, and delete mood, energy, stress, journal, and alcohol or other substance entries offline. Verify sensitive details stay out of notification previews. |
| 5. Review and Phase 1 polish | Planned | Review manual and imported activity together. Verify activity labels, empty and unavailable states, and the daily workflow on the owner's iPhone. |
| Phase 2. Period tracking | Deferred | Define scope and acceptance criteria when Phase 2 starts. |
| Calendar and Watch companion | Deferred | Follow the agreed scope in the product plan. |

## Current verification

- Both Today UI tests passed on the iPhone 17 simulator and the physical iPhone 17 Pro. They cover pinning, logging, undo, light mode by default, switching themes, and persistence across relaunches. The full accessibility review remains open.

## Development setup

- Generate the local Xcode project with `xcodegen generate`, then open `HabitTracker.xcodeproj`. The project specification is `project.yml`. The generated project and local signing edits are ignored.
- Run the Today UI test from Xcode’s Test action or with `xcodebuild -project HabitTracker.xcodeproj -scheme HabitTracker -destination 'platform=iOS Simulator,name=iPhone 17e' -parallel-testing-enabled NO test`.
- For the first device run, select the HabitTracker app target and your development team in Signing & Capabilities, then run on the connected iPhone. For on-device UI tests, use the same team for the UI-test target as well.
- Once device signing works, verify Apple Health read permissions, historical data, and one newly synced Watch workout early. Compare a day's step total, a night's sleep, and available outdoor and treadmill workouts against Apple Health on the same dates.

## Branches, commits, and pull requests

Use one task branch and focused PR per independently reviewable feature. Start from the appropriate current base after inspecting status. Combine related implementation and tests in the same commit, and use additional commits when they represent meaningful, reviewable steps. If a feature depends on another PR, record the base and merge order. Before handoff, supply exact paths, a copy-ready commit message, and a PR draft with Summary, Changes, Tests, and Notes. The owner runs commits, pushes, and PR creation and merges.
