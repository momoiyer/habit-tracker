import Foundation
import Observation

enum ActivityUnit: String, Codable, CaseIterable, Identifiable {
    case count, minutes, servings, steps

    var id: Self { self }
    var title: String { rawValue.capitalized }
    var shortLabel: String {
        switch self {
        case .count: "times"
        case .minutes: "min"
        case .servings: "servings"
        case .steps: "steps"
        }
    }
}

struct Habit: Codable, Identifiable {
    var id = UUID()
    var name: String
    var completions: Set<String> = []
    var configuredUnit: ActivityUnit?
    var configuredIncrement: Int?
    var configuredPinned: Bool?
    var entries: [String: [Int]]?
    var seedIcon: String?
    var healthSource: GoalSource?

    var unit: ActivityUnit { configuredUnit ?? .count }
    var increment: Int { configuredIncrement ?? 1 }
    var icon: String { seedIcon ?? "sparkle" }
    var isSeeded: Bool { seedIcon != nil }
    var isPinned: Bool { configuredPinned ?? !isSeeded }
    var goalSource: GoalSource { healthSource ?? .habit(id) }

    func amount(on date: Date, calendar: Calendar = .current) -> Int {
        amount(for: Self.dayKey(for: date, calendar: calendar))
    }

    func amount(for day: String) -> Int {
        if let values = entries?[day] { return values.reduce(0, +) }
        return completions.contains(day) ? 1 : 0
    }

    func hasEntry(on date: Date) -> Bool { amount(on: date) > 0 }

    private static func seed(_ index: Int, _ name: String, _ icon: String,
                             _ unit: ActivityUnit = .count, _ increment: Int = 1,
                             health: GoalSource? = nil) -> Habit {
        var habit = Habit(name: name)
        habit.id = UUID(uuid: (0, 0, 0, 0, 0, 0, 0x40, 0, 0x80, 0, 0, 0, 0, 0, 0, UInt8(index)))
        habit.configuredUnit = unit
        habit.configuredIncrement = increment
        habit.seedIcon = icon
        habit.healthSource = health
        return habit
    }

    static let seeds = [
        seed(1, "Yoga", "figure.cooldown", .minutes, 15, health: .workout(.yoga)),
        seed(2, "Outdoor walk", "figure.walk", .minutes, 20, health: .workout(.outdoorWalk)),
        seed(3, "Indoor walk", "figure.walk.motion", .minutes, 20, health: .workout(.indoorWalk)),
        seed(4, "Meditation", "brain.head.profile", .minutes, 10),
        seed(5, "Supplements", "pill"),
        seed(6, "Steps", "shoeprints.fill", .steps, 500, health: .steps),
        seed(7, "Water", "drop", .servings),
        seed(8, "Protein shake", "cup.and.saucer", .servings),
        seed(9, "Protein bar", "fork.knife", .servings),
        seed(10, "Chia water", "drop.circle", .servings),
        seed(11, "Journaling", "book.closed"),
        seed(12, "Shower", "shower"),
        seed(13, "Cardio", "heart", .minutes, 20)
    ]

    static func dayKey(for date: Date, calendar: Calendar = .current) -> String {
        let day = calendar.dateComponents([.era, .year, .month, .day], from: date)
        return "\(calendar.identifier)-\(day.era ?? 0)-\(day.year ?? 0)-\(day.month ?? 0)-\(day.day ?? 0)"
    }
}

@Observable
final class HabitStore {
    private(set) var habits: [Habit] = []
    var allActivities: [Habit] {
        let savedIDs = Set(habits.map(\.id))
        return habits + Habit.seeds.filter { !savedIDs.contains($0.id) }
    }

    private(set) var loadFailed = false
    private let file: URL

    init(directory: URL) {
        file = directory.appendingPathComponent("habits.json")
        reload()
    }

    func reload() {
        do {
            habits = try JSONDecoder().decode([Habit].self, from: Data(contentsOf: file))
            loadFailed = false
        } catch let error as CocoaError where error.code == .fileReadNoSuchFile {
            habits = []
            loadFailed = false
        } catch {
            loadFailed = true
        }
    }

    func add(_ name: String, unit: ActivityUnit = .count, increment: Int = 1) throws {
        let title = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else { return }
        var habit = Habit(name: title)
        habit.configuredUnit = unit
        habit.configuredIncrement = max(1, increment)
        try save(habits + [habit])
    }

    func setPinned(_ pinned: Bool, for id: Habit.ID) throws {
        guard var activity = allActivities.first(where: { $0.id == id }), activity.healthSource == nil else {
            return
        }
        activity.configuredPinned = pinned
        try saveActivity(activity)
    }

    func logIncrement(for id: Habit.ID, day: String) throws {
        guard let activity = allActivities.first(where: { $0.id == id }) else { return }
        try updateEntries(for: id, day: day) { $0 + [activity.increment] }
    }

    func undoIncrement(for id: Habit.ID, day: String) throws {
        try updateEntries(for: id, day: day) { Array($0.dropLast()) }
    }

    private func updateEntries(for id: Habit.ID, day: String, transform: ([Int]) -> [Int]) throws {
        guard var activity = allActivities.first(where: { $0.id == id }), activity.healthSource == nil else {
            return
        }
        let existing = activity.entries?[day] ?? (activity.completions.contains(day) ? [1] : [])
        var entries = activity.entries ?? [:]
        let updatedEntries = transform(existing)
        entries[day] = updatedEntries.isEmpty ? nil : updatedEntries
        activity.entries = entries
        activity.completions.remove(day)
        try saveActivity(activity)
    }

    private func saveActivity(_ activity: Habit) throws {
        var updated = habits
        if let index = updated.firstIndex(where: { $0.id == activity.id }) {
            updated[index] = activity
        } else {
            updated.append(activity)
        }
        try save(updated)
    }

    private func save(_ updated: [Habit]) throws {
        guard !loadFailed else { throw CocoaError(.fileWriteUnknown) }
        try FileManager.default.createDirectory(
            at: file.deletingLastPathComponent(), withIntermediateDirectories: true
        )
        try JSONEncoder().encode(updated).write(to: file, options: [.atomic, .completeFileProtection])
        habits = updated
    }
}
