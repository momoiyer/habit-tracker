import Foundation
import Observation

struct Habit: Codable, Identifiable {
    var id = UUID()
    var name: String
    var completions: Set<String> = []

    static func dayKey(for date: Date, calendar: Calendar = .current) -> String {
        let day = calendar.dateComponents([.era, .year, .month, .day], from: date)
        return "\(calendar.identifier)-\(day.era ?? 0)-\(day.year ?? 0)-\(day.month ?? 0)-\(day.day ?? 0)"
    }
}

@Observable
final class HabitStore {
    private(set) var habits: [Habit] = []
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

    func add(_ name: String) throws {
        let title = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else { return }
        try save(habits + [Habit(name: title)])
    }

    func setCompleted(_ completed: Bool, for id: Habit.ID, day: String) throws {
        guard let index = habits.firstIndex(where: { $0.id == id }) else { return }
        var updated = habits
        if completed {
            updated[index].completions.insert(day)
        } else {
            updated[index].completions.remove(day)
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
