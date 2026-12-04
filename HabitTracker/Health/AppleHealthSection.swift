import SwiftUI

struct AppleHealthSection: View {
    let today: Date
    @State private var reader = AppleHealthReader()

    @AppStorage("hasRequestedAppleHealth") private var hasRequestedAccess = false
    @Environment(\.scenePhase) private var scenePhase
    @State private var selectedDate: Date?
    @State private var snapshot: HealthDay?
    @State private var snapshotDate: Date?
    @State private var requestingAccess = false
    @State private var requestFailed = false
    @State private var refreshID = UUID()

    private var date: Date { selectedDate ?? today }
    private var visibleSnapshot: HealthDay? { snapshotDate == date ? snapshot : nil }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("From Apple Health")
                .font(.title2.weight(.semibold))
                .accessibilityAddTraits(.isHeader)
            if !AppleHealthReader.isAvailable {
                Text("Apple Health is unavailable on this device.")
                    .foregroundStyle(.secondary)
            } else if hasRequestedAccess {
                history
            } else {
                Text("See your steps, sleep, and workouts here.")
                    .foregroundStyle(.secondary)
                Button("Connect Apple Health") {
                    Task { await connect() }
                }
                .buttonStyle(.bordered)
                .disabled(requestingAccess)
            }
            if requestFailed {
                Text("Couldn’t request Apple Health access. Try again.")
                    .foregroundStyle(.secondary)
            }
        }
        .task(id: RefreshKey(date: date, active: scenePhase == .active && hasRequestedAccess, id: refreshID)) {
            guard AppleHealthReader.isAvailable, scenePhase == .active, hasRequestedAccess else { return }
            let requestedDate = date
            repeat {
                let result = await reader.readDay(requestedDate)
                guard !Task.isCancelled else { return }
                snapshotDate = requestedDate
                snapshot = result
                if requestedDate != today { return }
                try? await Task.sleep(for: .seconds(60))
            } while !Task.isCancelled
        }
    }

    private var history: some View {
        VStack(alignment: .leading, spacing: 12) {
            DatePicker("Health history", selection: Binding(
                get: { date },
                set: {
                    let day = Calendar.current.startOfDay(for: $0)
                    selectedDate = day == today ? nil : day
                }
            ), in: ...today, displayedComponents: .date)
            if let day = visibleSnapshot {
                LabeledContent("Steps", value: day.steps?.formatted() ?? "Unavailable")
                LabeledContent("Overnight sleep", value: day.sleep.map(duration) ?? "Unavailable")
                if let workouts = day.workouts, !workouts.isEmpty {
                    Text("Workouts").font(.headline)
                    ForEach(workouts) { workout in
                        VStack(alignment: .leading, spacing: 4) {
                            Text(workout.title)
                            Text("\(workout.start.formatted(date: .omitted, time: .shortened)) · \(duration(workout.duration)) · \(workout.source)")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                    }
                } else {
                    LabeledContent("Workouts", value: "No data available")
                }
            } else {
                ProgressView("Reading Apple Health")
            }
            Button("Refresh Apple Health") { refreshID = UUID() }
            if let day = visibleSnapshot, day.steps == nil, day.sleep == nil, day.workouts?.isEmpty != false {
                Text("You can review HabitTracker’s access in the Health app.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func connect() async {
        guard !requestingAccess else { return }
        requestingAccess = true
        requestFailed = false
        defer { requestingAccess = false }
        do {
            try await reader.requestReadAccess()
            hasRequestedAccess = true
        } catch {
            requestFailed = true
        }
    }

    private func duration(_ seconds: TimeInterval) -> String {
        Duration.seconds(seconds).formatted(.units(allowed: [.hours, .minutes], width: .narrow))
    }

    private struct RefreshKey: Equatable {
        let date: Date
        let active: Bool
        let id: UUID
    }
}
