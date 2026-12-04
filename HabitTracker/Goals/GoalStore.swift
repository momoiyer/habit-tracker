import Foundation
import Observation

struct GoalEntry: Codable, Identifiable {
    var id = UUID()
    let goal: Goal
    let date: Date
    let amount: Int
    var timeZone: TimeZone?

    func day(in calendar: Calendar = .current) -> Date {
        var original = calendar
        original.timeZone = timeZone ?? calendar.timeZone
        let components = original.dateComponents([.era, .year, .month, .day], from: date)
        return calendar.date(from: components) ?? calendar.startOfDay(for: date)
    }

    var goalID: Goal.ID { goal.id }
}

@Observable
final class GoalStore {
    private(set) var goals: [Goal] = []
    private(set) var entries: [GoalEntry] = []
    private(set) var loadFailed = false
    private let file: URL
    private var starterGoalsApplied = false

    init(directory: URL) {
        file = directory.appendingPathComponent("goals.json")
        reload()
    }

    func reload() {
        do {
            let data = try Data(contentsOf: file)
            let decoder = JSONDecoder()
            if let saved = try? decoder.decode(SavedGoals.self, from: data) {
                goals = saved.goals
                entries = saved.entries
                starterGoalsApplied = saved.starterGoalsApplied ?? false
            } else {
                // The first goals release stored a bare array.
                goals = try decoder.decode([Goal].self, from: data)
                entries = []
                starterGoalsApplied = false
            }
            loadFailed = false
        } catch let error as CocoaError where error.code == .fileReadNoSuchFile {
            goals = []
            entries = []
            starterGoalsApplied = false
            loadFailed = false
        } catch {
            loadFailed = true
        }
    }

    func applyStarterGoals(activities: [Habit], on date: Date = .now) throws {
        guard !loadFailed, !starterGoalsApplied else { return }
        func sources(named name: String) -> Set<GoalSource> {
            Set((Habit.seeds + activities)
                .filter { $0.name.caseInsensitiveCompare(name) == .orderedSame }
                .map(\.goalSource))
        }
        let shakes = sources(named: "Protein shake")
        let showers = sources(named: "Shower")
        var updated = goals
        if let latestShake = updated.indices.filter({
            shakes.contains(updated[$0].source) && updated[$0].period == .weekly
        }).max(by: { updated[$0].startDate < updated[$1].startDate }) {
            updated[latestShake].period = .daily
        }

        if !updated.contains(where: { showers.contains($0.source) }),
           let shower = Habit.seeds.first(where: { $0.name == "Shower" }) {
            updated.append(Goal(source: shower.goalSource, period: .daily, target: 1,
                                startDate: date, startTimeZone: .current, unit: .count))
        }
        try persist(goals: updated, entries: entries, applyingStarterGoals: true)
    }

    func save(_ goal: Goal) throws {
        var updated = goals
        if let index = updated.firstIndex(where: { $0.id == goal.id }) {
            guard updated[index].measure == goal.measure || !entries.contains(where: { $0.goalID == goal.id })
            else { throw CocoaError(.validationMissingMandatoryProperty) }
            updated[index] = goal
        } else {
            updated.append(goal)
        }
        try persist(goals: updated, entries: entries)
    }

    func remove(_ id: Goal.ID) throws {
        try persist(goals: goals.filter { $0.id != id }, entries: entries)
    }

    func addEntry(goal: Goal, amount: Int, date: Date) throws {
        let calendar = Calendar.current
        let day = calendar.startOfDay(for: date)
        guard let current = goals.first(where: { $0.id == goal.id }),
              day <= calendar.startOfDay(for: .now),
              current.isActive(on: day),
              (1...10_000_000).contains(amount),
              !current.countsCompletedDays || amount == 1
        else { throw CocoaError(.validationMissingMandatoryProperty) }

        let previous = current.usesDailyTotal ? entries.filter {
            $0.goalID != current.id || $0.day(in: calendar) != day
        } : entries
        try persist(goals: goals, entries: previous + [GoalEntry(goal: current, date: day, amount: amount, timeZone: calendar.timeZone)])
    }

    func removeEntry(_ id: UUID) throws {
        try persist(goals: goals, entries: entries.filter { $0.id != id })
    }

    private func persist(goals updated: [Goal], entries updatedEntries: [GoalEntry],
                         applyingStarterGoals: Bool = false) throws {
        guard !loadFailed else { throw CocoaError(.fileWriteUnknown) }
        try FileManager.default.createDirectory(
            at: file.deletingLastPathComponent(), withIntermediateDirectories: true
        )
        let applied = starterGoalsApplied || applyingStarterGoals
        let saved = SavedGoals(goals: updated, entries: updatedEntries, starterGoalsApplied: applied)
        try JSONEncoder().encode(saved).write(to: file, options: [.atomic, .completeFileProtection])
        goals = updated
        entries = updatedEntries
        starterGoalsApplied = applied
    }

    private struct SavedGoals: Codable {
        let goals: [Goal]
        let entries: [GoalEntry]
        let starterGoalsApplied: Bool?
    }
}
