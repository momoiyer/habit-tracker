import Foundation
import Observation

@Observable
final class GoalStore {
    private(set) var goals: [Goal] = []
    private(set) var loadFailed = false
    private let file: URL

    init(directory: URL) {
        file = directory.appendingPathComponent("goals.json")
        reload()
    }

    func reload() {
        do {
            goals = try JSONDecoder().decode([Goal].self, from: Data(contentsOf: file))
            loadFailed = false
        } catch let error as CocoaError where error.code == .fileReadNoSuchFile {
            goals = []
            loadFailed = false
        } catch {
            loadFailed = true
        }
    }

    func save(_ goal: Goal) throws {
        var updated = goals
        if let index = updated.firstIndex(where: { $0.id == goal.id }) {
            updated[index] = goal
        } else {
            updated.append(goal)
        }
        try persist(updated)
    }

    func remove(_ id: Goal.ID) throws {
        try persist(goals.filter { $0.id != id })
    }

    private func persist(_ updated: [Goal]) throws {
        guard !loadFailed else { throw CocoaError(.fileWriteUnknown) }
        try FileManager.default.createDirectory(
            at: file.deletingLastPathComponent(), withIntermediateDirectories: true
        )
        try JSONEncoder().encode(updated).write(to: file, options: [.atomic, .completeFileProtection])
        goals = updated
    }
}
