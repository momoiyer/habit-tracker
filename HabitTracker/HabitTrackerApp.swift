import SwiftUI

@main
struct HabitTrackerApp: App {
    private let store: HabitStore
    private let goals: GoalStore
    private let preferences: UserDefaults

    init() {
        #if DEBUG
        if let argument = CommandLine.arguments.first(where: { $0.hasPrefix("--test-store=") }) {
            let directory = FileManager.default.temporaryDirectory
                .appendingPathComponent(String(argument.dropFirst("--test-store=".count)))
            store = HabitStore(directory: directory)
            goals = GoalStore(directory: directory)
            preferences = UserDefaults(suiteName: directory.lastPathComponent) ?? .standard
            return
        }
        #endif
        store = HabitStore(directory: URL.applicationSupportDirectory)
        goals = GoalStore(directory: URL.applicationSupportDirectory)
        preferences = .standard
    }

    var body: some Scene {
        WindowGroup {
            TodayView(store: store, goals: goals)
                .defaultAppStorage(preferences)
                .task(id: store.loadFailed || goals.loadFailed) {
                    guard !store.loadFailed else { return }
                    do {
                        try goals.applyStarterGoals(activities: store.allActivities)
                        try goals.applyInitialHistory(activities: store.allActivities)
                    } catch {
                        // A later launch or return from a protected-data error can retry setup.
                    }
                }
        }
    }
}
