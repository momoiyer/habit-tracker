import Foundation
import Observation

enum ActivityUnit: String, Codable, CaseIterable, Identifiable {
    case count, minutes, servings, steps, halfDrinks

    var id: Self { self }
    var title: String { self == .halfDrinks ? "Standard drinks" : rawValue.capitalized }
    var shortLabel: String {
        switch self {
        case .halfDrinks: "half drinks"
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
        seed(20, nightBrushingName, "tooth", checklist: true),
        seed(21, "Reading", "book", .minutes, 15),
        seed(22, "Knitting", "scissors", .minutes, 15),
        seed(23, "Master Mind", "play.rectangle", .minutes, 10),
        seed(24, "Bath", "bathtub"),
        seed(25, "Sex", "heart.fill"),
        seed(26, "Alcohol", "wineglass", .halfDrinks, 2)
    ]

    // Only match catalog IDs. A custom activity with the same name keeps its own behavior.
    private var catalogIndex: UInt8? {
        Self.seeds.contains { $0.id == id } ? id.uuid.15 : nil
    }

    enum Category: String, CaseIterable {
        case movement = "Movement", learning = "Learning & hobbies", care = "Care & rest"
        case nutrition = "Food & drink", personal = "Personal", other = "Other"
    }

    var category: Category {
        switch catalogIndex {
        case 21, 22, 23, 11: .learning
        case 4, 5, 12, 14, 17, 20, 24: .care
        case 1, 2, 3, 6, 13, 15, 18, 19: .movement
        case 7, 8, 9, 10, 16: .nutrition
        case 25, 26: .personal
        default: .other
        }
    }

    var isLifeLog: Bool { (21...26).contains(catalogIndex ?? 0) }
    var supportsGoal: Bool { !isChecklist && !isNightBrushing && category != .personal }
    var isClass: Bool { catalogIndex == 23 }

    var suggestedPeriod: GoalPeriod { isClass ? .daily : unit == .minutes ? .weekly : .monthly }
    func suggestedAmount(for period: GoalPeriod) -> Int {
        period == .weekly && unit == .minutes ? 60 : increment
    }

    func quantity(_ amount: Int) -> String {
        if unit == .halfDrinks {
            let drinks = Double(amount) / 2
            return "\(drinks.formatted()) standard \(amount == 2 ? "drink" : "drinks")"
        }
        if unit == .count && amount == 1 { return "1 time" }
        return "\(amount.formatted()) \(unit.shortLabel)"
    }

    func summary(_ period: GoalPeriod, through date: Date, calendar: Calendar = .current) -> (amount: Int, days: Int, loggedDays: Int) {
        guard var day = calendar.dateInterval(of: period.component, for: date)?.start else { return (0, 0, 0) }
        var total = 0
        var days = 0
        var loggedDays = 0
        while day <= date {
            let value = amount(on: day, calendar: calendar)
            total += value
            if value > 0 { days += 1 }
            if entries?[Self.dayKey(for: day, calendar: calendar)] != nil { loggedDays += 1 }
            guard let next = calendar.date(byAdding: .day, value: 1, to: day) else { break }
            day = next
        }
        return (total, days, loggedDays)
    }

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

    func record(_ id: Habit.ID, on date: Date, amount: Int?, replacing index: Int? = nil) throws {
        guard var activity = allActivities.first(where: { $0.id == id }), activity.isLifeLog,
              Calendar.current.startOfDay(for: date) <= Calendar.current.startOfDay(for: .now)
        else { throw CocoaError(.validationMissingMandatoryProperty) }
        let key = Habit.dayKey(for: date)
        var entries = activity.entries ?? [:]
        var values = entries[key] ?? []
        if let index {
            guard values.indices.contains(index) else { throw CocoaError(.validationMissingMandatoryProperty) }
            values.remove(at: index)
        }
        if let amount {
            guard (1...1440).contains(amount) || (amount == 0 && activity.unit == .halfDrinks)
            else { throw CocoaError(.validationMissingMandatoryProperty) }
            if amount == 0 {
                guard values.isEmpty else { throw CocoaError(.validationMissingMandatoryProperty) }
            } else if values == [0] {
                values = []
            }
            values.insert(amount, at: min(index ?? values.count, values.count))
        }
        entries[key] = values.isEmpty ? nil : values
        activity.entries = entries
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
