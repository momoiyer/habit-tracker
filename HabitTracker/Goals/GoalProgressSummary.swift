import SwiftUI

struct GoalProgressData {
    var workouts: [HealthWorkout]?
    var steps: [Date: Int] = [:]
    var sleep: [Date: TimeInterval] = [:]

    func amount(for goal: Goal, habits: [Habit], entries: [GoalEntry],
                on date: Date, calendar: Calendar = .current) -> Int? {
        guard let window = goal.habitWindow(on: date, calendar: calendar) else { return nil }
        let entries = entries.filter {
            let day = $0.day(in: calendar)
            return $0.goalID == goal.id && window.contains(day) && day <= date
        }

        switch goal.source {
        case .habit(let id):
            let habit = habits.first { $0.id == id }
            let recorded = habit.map { goal.habitProgress($0, on: date, calendar: calendar) } ?? 0
            let added = entries.filter { entry in
                !goal.countsCompletedDays || (habit?.amount(on: entry.day(in: calendar), calendar: calendar) ?? 0) == 0
            }
            return recorded + added.reduce(0) { $0 + $1.amount }
        case .workout:
            let recorded = workouts.map { goal.workoutCount($0, on: date, calendar: calendar) }
            guard recorded != nil || !entries.isEmpty else { return nil }
            return (recorded ?? 0) + entries.reduce(0) { $0 + $1.amount }
        case .steps, .sleep:
            var days = goal.source == .steps ? steps : sleep.mapValues { Int($0 / 60) }
            for entry in entries {
                days[entry.day(in: calendar)] = entry.amount
            }
            let eligible = days.filter { window.contains($0.key) && $0.key <= date }
            return eligible.isEmpty ? nil : eligible.values.reduce(0, +)
        }
    }
}

struct GoalProgressSummary<Content: View>: View {
    let goals: [Goal]
    let habits: [Habit]
    let date: Date
    let entries: [GoalEntry]
    let refreshID: UUID
    @ViewBuilder let content: ([Goal.ID: Int]) -> Content

    @AppStorage("hasRequestedAppleHealth") private var hasRequestedAccess = false
    @Environment(\.scenePhase) private var scenePhase
    @State private var reader = AppleHealthReader()
    @State private var snapshot: Snapshot?

    private var query: Query {
        Query(
            day: Calendar.current.startOfDay(for: date),
            workoutStart: goals.compactMap { goal in
                guard case .workout = goal.source else { return nil }
                return goal.workoutWindow(on: date)?.lowerBound
            }.min(),
            stepsStart: earliest(for: .steps),
            sleepStart: earliest(for: .sleep),
            active: hasRequestedAccess && scenePhase == .active && AppleHealthReader.isAvailable,
            refreshID: refreshID
        )
    }

    var body: some View {
        let query = query
        let data = snapshot?.query == query ? snapshot?.data ?? GoalProgressData() : GoalProgressData()
        let amounts = goals.reduce(into: [Goal.ID: Int]()) { amounts, goal in
            amounts[goal.id] = data.amount(for: goal, habits: habits, entries: entries, on: date)
        }
        content(amounts)
            .task(id: query) {
                guard query.active, query.workoutStart != nil || query.stepsStart != nil || query.sleepStart != nil
                else { return }
                repeat {
                    let startOfNextDay = Calendar.current.date(byAdding: .day, value: 1, to: query.day) ?? date
                    let end = min(.now, startOfNextDay)
                    let data = await reader.goalProgress(
                        workoutStart: query.workoutStart, stepsStart: query.stepsStart,
                        sleepStart: query.sleepStart, end: end, day: query.day
                    )
                    guard !Task.isCancelled else { return }
                    snapshot = Snapshot(query: query, data: data)
                    if !Calendar.current.isDateInToday(query.day) { return }
                    try? await Task.sleep(for: .seconds(60))
                } while !Task.isCancelled
            }
    }

    private func earliest(for source: GoalSource) -> Date? {
        goals.filter { $0.source == source }.compactMap { $0.habitWindow(on: date)?.lowerBound }.min()
    }

    private struct Query: Equatable {
        let day: Date
        let workoutStart: Date?
        let stepsStart: Date?
        let sleepStart: Date?
        let active: Bool
        let refreshID: UUID
    }

    private struct Snapshot {
        let query: Query
        let data: GoalProgressData
    }
}


private extension AppleHealthReader {
    func goalProgress(workoutStart: Date?, stepsStart: Date?, sleepStart: Date?,
                      end: Date, day: Date) async -> GoalProgressData {
        async let workouts = readWorkouts(from: workoutStart, end: end)
        async let steps = readSteps(from: stepsStart, end: end)
        async let sleep = readSleep(from: sleepStart, day: day)
        return await GoalProgressData(workouts: workouts, steps: steps, sleep: sleep)
    }

    private func readWorkouts(from start: Date?, end: Date) async -> [HealthWorkout]? {
        guard let start, start < end else { return nil }
        let result = try? await readWorkouts(from: start, to: end)
        // HealthKit can return an empty array when reading is restricted.
        return result?.isEmpty == false ? result : nil
    }

    private func readSteps(from start: Date?, end: Date) async -> [Date: Int] {
        guard let start, start < end else { return [:] }
        return (try? await readStepDays(from: start, to: end)) ?? [:]
    }

    private func readSleep(from start: Date?, day: Date) async -> [Date: TimeInterval] {
        guard let start else { return [:] }
        return (try? await readSleepDays(from: start, through: day)) ?? [:]
    }
}
