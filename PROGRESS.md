# Project progress

The [product plan](PLAN.md) records scope and decisions. This tracker records delivery order, status, and verification. Update the relevant row when work starts, a blocker appears, or a PR merges. Add the PR link and actual verification results as they become available. Keep personal health records out of this file, commits, and PR screenshots.

| Milestone | Status | Acceptance and verification |
| --- | --- | --- |
| Plan and delivery tracker | Ready for review | Phase 1 scope, first experience, and PR sequence recorded. |
| 1. Native app foundation and Today | Planned | Launch on iPhone. Create a habit, log it in one tap from Today, undo it, and reopen the app with the correct state. Review with synthetic data on small screens, with large text, VoiceOver, and Reduce Motion. |
| 2. Apple Health history and refresh | Planned | Read steps, sleep, and workouts on the owner's phone. Verify available history, a newly synced Watch workout, missing data, and duplicate-free refreshes. |
| 3. Daily, weekly, and monthly goals | Planned | Verify period boundaries and start dates using synthetic cases. An eligible imported workout contributes once. |
| 4. Check-ins and private logs | Planned | Save, edit, and delete mood, energy, stress, journal, and alcohol or other substance entries offline. Verify sensitive details stay out of notification previews. |
| 5. Review and Phase 1 polish | Planned | Review manual and imported activity together. Verify activity labels, empty and unavailable states, and the daily workflow on the owner's iPhone. |
| Phase 2. Period tracking | Deferred | Define scope and acceptance criteria when Phase 2 starts. |
| Calendar and Watch companion | Deferred | Follow the agreed scope in the product plan. |

## Before coding

- The selected Xcode installation is at `/Applications/Xcode.app`. The initial Git check reported an Xcode license prompt. A later Git status check succeeded on main. Verify the native toolchain and signing before the first device build.
- Make a quick, disposable real-device HealthKit check once coding is authorized. Verify signing, per-type read permission, historical data, and one newly synced Watch workout early. Compare a day's step total, a night's sleep, and available outdoor and treadmill workouts against Apple Health on the same dates. The Today design can progress independently.
- No app implementation has started.

## Branches, commits, and pull requests

Use one task branch and focused PR per independently reviewable feature. Start from the appropriate current base after inspecting status. Combine related implementation and tests in the same commit, and use additional commits when they represent meaningful, reviewable steps. If a feature depends on another PR, record the base and merge order. Before handoff, supply exact paths, a copy-ready commit message, and a PR draft with Summary, Changes, Tests, and Notes. The owner runs commits, pushes, and PR creation and merges.
