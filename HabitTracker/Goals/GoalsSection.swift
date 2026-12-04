import SwiftUI

struct GoalsSection: View {
    let store: GoalStore
    let habits: [Habit]
    let now: Date

    @AppStorage("hasRequestedAppleHealth") private var hasRequestedAccess = false
    @Environment(\.scenePhase) private var scenePhase
    @State private var reader = AppleHealthReader()
    @State private var editor: Editor?
    @State private var snapshot: WorkoutSnapshot?

    private var workoutStart: Date? {
        store.goals.compactMap { goal in
            guard case .workout = goal.source else { return nil as Date? }
            return goal.workoutWindow(on: now)?.lowerBound
        }.min()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Your goals")
                .font(.title2.weight(.semibold))
                .accessibilityAddTraits(.isHeader)
            if store.loadFailed {
                Text("Couldn’t load your goals.")
                Button("Try again", action: store.reload)
            } else {
                ForEach(store.goals) { goal in
                    goalRow(goal)
                }
                Button {
                    editor = Editor(goal: nil)
                } label: {
                    Label("Add goal", systemImage: "target")
                        .frame(minHeight: 44)
                }
                .buttonStyle(.bordered)
            }
        }
        .sheet(item: $editor) { editor in
            GoalEditor(store: store, habits: habits, goal: editor.goal)
        }
        .task(id: RefreshKey(start: workoutStart, active: scenePhase == .active && hasRequestedAccess)) {
            guard scenePhase == .active, hasRequestedAccess, AppleHealthReader.isAvailable,
                  let start = workoutStart else { return }
            repeat {
                let end = Date()
                let workouts = try? await reader.readWorkouts(from: start, to: end)
                guard !Task.isCancelled else { return }
                snapshot = WorkoutSnapshot(start: start, workouts: workouts)
                try? await Task.sleep(for: .seconds(60))
            } while !Task.isCancelled
        }
    }

    private func goalRow(_ goal: Goal) -> some View {
        let count = count(for: goal)
        return Button {
            editor = Editor(goal: goal)
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text(title(for: goal.source)).font(.headline)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.footnote.weight(.semibold))
                        .accessibilityHidden(true)
                }
                if let count {
                    Text("\(count) of \(goal.target) · \(goal.period.title)")
                        .foregroundStyle(.secondary)
                        .accessibilityIdentifier("goal-progress")
                    ProgressView(value: Double(min(count, goal.target)), total: Double(goal.target))
                        .accessibilityHidden(true)
                } else {
                    Text("\(goal.target) target · \(goal.period.title)")
                        .foregroundStyle(.secondary)
                    Text(hasRequestedAccess ? "No workout data available" : "Connect Apple Health to track progress")
                        .foregroundStyle(.secondary)
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.background, in: RoundedRectangle(cornerRadius: 16))
        }
        .buttonStyle(.plain)
    }

    private func title(for source: GoalSource) -> String {
        switch source {
        case .habit(let id): habits.first { $0.id == id }?.name ?? "Habit"
        case .workout(let kind): kind.title
        }
    }

    private func count(for goal: Goal) -> Int? {
        switch goal.source {
        case .habit(let id):
            return habits.first { $0.id == id }.map { goal.habitCount($0, on: now) }
        case .workout:
            guard hasRequestedAccess, let start = workoutStart,
                  let snapshot, snapshot.start == start,
                  let workouts = snapshot.workouts, let window = goal.workoutWindow(on: now),
                  workouts.contains(where: { window.contains($0.start) && $0.start <= now })
            else { return nil }
            return goal.workoutCount(workouts, on: now)
        }
    }

    private struct Editor: Identifiable {
        let id = UUID()
        let goal: Goal?
    }

    private struct RefreshKey: Equatable {
        let start: Date?
        let active: Bool
    }

    private struct WorkoutSnapshot {
        let start: Date
        let workouts: [HealthWorkout]?
    }
}
