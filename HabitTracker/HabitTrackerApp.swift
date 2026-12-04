import SwiftUI

@main
struct HabitTrackerApp: App {
    private let store: HabitStore

    init() {
        #if DEBUG
        if let argument = CommandLine.arguments.first(where: { $0.hasPrefix("--test-store=") }) {
            let directory = FileManager.default.temporaryDirectory
                .appendingPathComponent(String(argument.dropFirst("--test-store=".count)))
            store = HabitStore(directory: directory)
            return
        }
        #endif
        store = HabitStore(directory: URL.applicationSupportDirectory)
    }

    var body: some Scene {
        WindowGroup {
            TodayView(store: store)
        }
    }
}
