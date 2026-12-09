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
    var entries: [String: [Int]]?
    var seedIcon: String?
    var configuredIcon: String?
    var healthSource: GoalSource?
    var catalogRevision: Int?
    var configuredChecklist: Bool?
    var checkmarks: [String: Bool]?

    var unit: ActivityUnit { configuredUnit ?? .count }
    var increment: Int { configuredIncrement ?? 1 }
    var icon: String { configuredIcon ?? seedIcon ?? "sparkle" }
    var hasHistory: Bool { !completions.isEmpty || entries?.isEmpty == false }
    var goalSource: GoalSource { healthSource ?? .habit(id) }
    var isChecklist: Bool {
        guard healthSource == nil else { return false }
        if let configuredChecklist { return configuredChecklist }
        return Self.seeds.contains { $0.id == id && $0.configuredChecklist == true }
            || Self.checklistNames.contains(name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased())
    }

    private static let nightBrushingNames: Set<String> = ["brush teeth", "brush teeth at night", "night brushing"]
    static let nightBrushingName = "Brush teeth at night"

    var isNightBrushing: Bool {
        healthSource == nil && Self.nightBrushingNames.contains(name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased())
    }

    var isCanonicalNightBrushing: Bool {
        id == Self.seeds.first { $0.name == Self.nightBrushingName }?.id
    }

    static func visibleCatalog(_ activities: [Habit]) -> [Habit] {
        activities.filter { $0.isCanonicalNightBrushing || !$0.isNightBrushing }
    }

    private static let checklistNames: Set<String> = [
        "morning supplement", "morning supplements", "night supplement", "night supplements",
        "supplements", "protein shake", "protein intake", "protein bar", "chia water",
        "journaling", "shower", "coffee", "brush teeth", "brush teeth at night", "night brushing"
    ]

    func isChecked(on date: Date, entries: [GoalEntry], calendar: Calendar = .current,
                   variants: [Habit] = []) -> Bool {
        let day = Self.dayKey(for: date, calendar: calendar)
        if let checked = checkmarks?[day] { return checked }
        if amount(for: day) > 0 || entries.contains(where: {
            $0.goal.source == goalSource && calendar.isDate($0.day(in: calendar), inSameDayAs: date)
        }) {
            return true
        }
        return isCanonicalNightBrushing && variants.contains {
            $0.id != id && $0.isNightBrushing && $0.isChecked(on: date, entries: entries, calendar: calendar)
        }
    }

    func hasRecordedCheckmark(on date: Date, calendar: Calendar = .current) -> Bool {
        checkmarks?[Self.dayKey(for: date, calendar: calendar)] == true
    }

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
                             health: GoalSource? = nil, checklist: Bool? = nil) -> Habit {
        var habit = Habit(name: name)
        habit.id = UUID(uuid: (0, 0, 0, 0, 0, 0, 0x40, 0, 0x80, 0, 0, 0, 0, 0, 0, UInt8(index)))
        habit.configuredUnit = unit
        habit.configuredIncrement = increment
        habit.seedIcon = icon
        habit.healthSource = health
        habit.catalogRevision = index == 20 ? 2 : 1
        habit.configuredChecklist = checklist
        return habit
    }

    static let seeds = [
        seed(1, "Yoga", "figure.yoga", .minutes, 15, health: .workout(.yoga)),
        seed(2, "Outdoor walk", "figure.walk", .minutes, 20, health: .workout(.outdoorWalk)),
        seed(3, "Indoor walk (treadmill)", WorkoutGoalKind.indoorWalk.icon, .minutes, 20, health: .workout(.indoorWalk)),
        seed(4, "Meditation", "brain.head.profile", .minutes, 10),
        seed(5, "Morning supplement", "pill", checklist: true),
        seed(6, "Steps", "shoeprints.fill", .steps, 500, health: .steps),
        seed(7, "Water", "drop", .servings),
        seed(8, "Protein shake", "waterbottle", .servings, checklist: true),
        seed(9, "Protein bar", "fork.knife", .servings, checklist: true),
        seed(10, "Chia water", "drop.circle", .servings, checklist: true),
        seed(11, "Journaling", "book.closed", checklist: true),
        seed(12, "Shower", "shower", checklist: true),
        seed(13, "Cardio", "heart", .minutes, 20),
        seed(14, "Sleep", "moon.zzz", .minutes, 480, health: .sleep),
        seed(15, "Workout", "figure.strengthtraining.traditional", .minutes, 30, health: .workout(.anyWorkout)),
        seed(16, "Coffee", "cup.and.saucer", .servings, checklist: true),
        seed(17, "Night supplement", "pill.fill", checklist: true),
        seed(18, "Indoor cycling (spin bike)", WorkoutGoalKind.indoorCycling.icon, .minutes, 30,
             health: .workout(.indoorCycling)),
        seed(19, "Outdoor cycling", WorkoutGoalKind.outdoorCycling.icon, .minutes, 30,
             health: .workout(.outdoorCycling)),
        seed(20, nightBrushingName, "tooth", checklist: true)
    ]

    func applyingCatalogDefaults() -> Habit {
        guard let seed = Self.seeds.first(where: { $0.id == id }) else { return self }
        if seed.name == Self.nightBrushingName, catalogRevision != seed.catalogRevision {
            var updated = self
            if isNightBrushing { updated.name = seed.name }
            updated.seedIcon = seed.seedIcon
            updated.catalogRevision = seed.catalogRevision
            if updated.configuredIcon == "mouth" { updated.configuredIcon = nil }
            return updated
        }
        guard catalogRevision == nil else { return self }
        let previous: (name: String, icon: String)
        switch seed.name {
        case "Indoor walk (treadmill)": previous = ("Indoor walk", "figure.indoor.walk")
        case "Morning supplement": previous = ("Supplements", "pill")
        case "Protein shake": previous = ("Protein shake", "cup.and.saucer")
        default: return self
        }

        var updated = self
        if updated.name == previous.name { updated.name = seed.name }
        if updated.configuredIcon == previous.icon { updated.configuredIcon = nil }
        updated.seedIcon = seed.seedIcon
        updated.catalogRevision = seed.catalogRevision
        return updated
    }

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
                .map { $0.applyingCatalogDefaults() }
            loadFailed = false
        } catch let error as CocoaError where error.code == .fileReadNoSuchFile {
            habits = []
            loadFailed = false
        } catch {
            loadFailed = true
        }
    }

    func add(_ name: String, unit: ActivityUnit = .count, increment: Int = 1, icon: String = "sparkle", checklist: Bool = false) throws {
        let title = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else { return }
        var habit = Habit(name: title)
        habit.configuredUnit = unit
        habit.configuredIncrement = max(1, increment)
        habit.configuredIcon = icon
        habit.configuredChecklist = checklist
        try save(habits + [habit])
    }

    func updateActivity(id: Habit.ID, name: String, unit: ActivityUnit, increment: Int, icon: String, checklist: Bool? = nil) throws {
        let title = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty, var activity = allActivities.first(where: { $0.id == id }) else { return }
        guard unit == activity.unit || (activity.healthSource == nil && !activity.hasHistory) else {
            throw CocoaError(.validationMissingMandatoryProperty)
        }
        activity.name = title
        activity.configuredUnit = unit
        activity.configuredIncrement = max(1, increment)
        activity.configuredIcon = icon
        if let checklist, activity.healthSource == nil { activity.configuredChecklist = checklist }
        try saveActivity(activity)
    }

    func setChecked(_ checked: Bool, for id: Habit.ID, on date: Date) throws {
        guard var activity = allActivities.first(where: { $0.id == id }), activity.isChecklist,
              Calendar.current.compare(date, to: .now, toGranularity: .day) != .orderedDescending
        else { throw CocoaError(.validationMissingMandatoryProperty) }

        var checkmarks = activity.checkmarks ?? [:]
        checkmarks[Habit.dayKey(for: date)] = checked
        activity.checkmarks = checkmarks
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
