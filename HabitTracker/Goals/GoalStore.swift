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
            } else {
                // The first goals release stored a bare array.
                goals = try decoder.decode([Goal].self, from: data)
                entries = []
            }
            loadFailed = false
        } catch let error as CocoaError where error.code == .fileReadNoSuchFile {
            goals = []
            entries = []
            loadFailed = false
        } catch {
            loadFailed = true
        }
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

    private func persist(goals updated: [Goal], entries updatedEntries: [GoalEntry]) throws {
        guard !loadFailed else { throw CocoaError(.fileWriteUnknown) }
        try FileManager.default.createDirectory(
            at: file.deletingLastPathComponent(), withIntermediateDirectories: true
        )
        let saved = SavedGoals(goals: updated, entries: updatedEntries)
        try JSONEncoder().encode(saved).write(to: file, options: [.atomic, .completeFileProtection])
        goals = updated
        entries = updatedEntries
    }

    private struct SavedGoals: Codable {
        let goals: [Goal]
        let entries: [GoalEntry]
    }
}
