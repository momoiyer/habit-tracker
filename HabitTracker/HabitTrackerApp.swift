import SwiftUI

@main
struct HabitTrackerApp: App {
    private let store: HabitStore
    private let preferences: UserDefaults

    init() {
        #if DEBUG
        if let argument = CommandLine.arguments.first(where: { $0.hasPrefix("--test-store=") }) {
            let directory = FileManager.default.temporaryDirectory
                .appendingPathComponent(String(argument.dropFirst("--test-store=".count)))
            store = HabitStore(directory: directory)
            preferences = UserDefaults(suiteName: directory.lastPathComponent) ?? .standard
            return
        }
        #endif
        store = HabitStore(directory: URL.applicationSupportDirectory)
        preferences = .standard
    }

    var body: some Scene {
        WindowGroup {
            TodayView(store: store)
                .defaultAppStorage(preferences)
        }
    }
}
