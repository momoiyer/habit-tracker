import SwiftUI

struct AppleHealthSection: View {
    let date: Date
    let isToday: Bool

    @AppStorage("hasRequestedAppleHealth") private var hasRequestedAccess = false
    @Environment(\.scenePhase) private var scenePhase
    @State private var reader = AppleHealthReader()
    @State private var snapshot: HealthDay?
    @State private var snapshotDate: Date?
    @State private var refreshID = UUID()

    private var day: Date { Calendar.current.startOfDay(for: date) }
    private var shouldRead: Bool {
        AppleHealthReader.isAvailable && hasRequestedAccess && scenePhase == .active
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("From Apple Health")
                .font(.title2.weight(.semibold))
                .accessibilityAddTraits(.isHeader)
            if !AppleHealthReader.isAvailable {
                Text("Apple Health is unavailable on this device.")
                    .foregroundStyle(.secondary)
            } else if !hasRequestedAccess {
                Text("Connect Apple Health in Settings to see steps, sleep, and workouts here.")
                    .foregroundStyle(.secondary)
            } else if snapshotDate == day, let snapshot {
                records(snapshot)
            } else {
                ProgressView("Reading Apple Health")
            }
            if hasRequestedAccess && AppleHealthReader.isAvailable {
                Button("Refresh Apple Health") { refreshID = UUID() }
            }
        }
        .task(id: RefreshKey(date: day, active: shouldRead, isToday: isToday, refreshID: refreshID)) {
            guard shouldRead else { return }
            let requestedDate = day
            repeat {
                let result = await reader.readDay(requestedDate)
                guard !Task.isCancelled else { return }
                snapshotDate = requestedDate
                snapshot = result
                if !isToday { return }
                try? await Task.sleep(for: .seconds(60))
            } while !Task.isCancelled
        }
    }

    private func records(_ snapshot: HealthDay) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            LabeledContent {
                Text(snapshot.steps?.formatted() ?? "Unavailable")
            } label: {
                Label("Steps", systemImage: "figure.walk")
            }
            LabeledContent {
                Text(snapshot.sleep.map(duration) ?? "Unavailable")
            } label: {
                Label("Overnight sleep", systemImage: "moon.zzz")
            }

            if let workouts = snapshot.workouts, !workouts.isEmpty {
                Text("Workouts").font(.headline)
                ForEach(workouts) { workout in
                    Label {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(workout.title)
                            Text("\(workout.start.formatted(date: .omitted, time: .shortened)) · \(duration(workout.duration)) · \(workout.source)")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                    } icon: {
                        Image(systemName: workoutSymbol(workout))
                    }
                }
            } else {
                LabeledContent("Workouts", value: "No data available")
            }

            if snapshot.steps == nil, snapshot.sleep == nil, snapshot.workouts?.isEmpty != false {
                Text("You can review HabitTracker’s access in the Health app.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func duration(_ seconds: TimeInterval) -> String {
        Duration.seconds(seconds).formatted(.units(allowed: [.hours, .minutes], width: .narrow))
    }

    private func workoutSymbol(_ workout: HealthWorkout) -> String {
        switch workout.activity {
        case .walking: workout.indoors == true ? "figure.indoor.walk" : "figure.walk"
        case .yoga: "figure.yoga"
        case .running: "figure.run"
        case .cycling: "bicycle"
        case .hiking: "figure.hiking"
        case .swimming: "figure.pool.swim"
        default: "figure.cooldown"
        }
    }

    private struct RefreshKey: Equatable {
        let date: Date
        let active: Bool
        let isToday: Bool
        let refreshID: UUID
    }
}
