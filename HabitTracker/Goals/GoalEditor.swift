import SwiftUI

struct GoalEditor: View {
    let store: GoalStore
    let habits: [Habit]
    let goal: Goal?

    @Environment(\.dismiss) private var dismiss
    @State private var source: GoalSource
    @State private var period: GoalPeriod
    @State private var target: Int
    @State private var saveFailed = false
    @State private var confirmingRemoval = false

    init(store: GoalStore, habits: [Habit], goal: Goal?) {
        self.store = store
        self.habits = habits
        self.goal = goal
        _source = State(initialValue: goal?.source ?? habits.first.map { .habit($0.id) } ?? .workout(.anyWorkout))
        _period = State(initialValue: goal?.period ?? .weekly)
        _target = State(initialValue: goal?.target ?? 1)
    }

    private var maximumTarget: Int {
        switch source {
        case .workout: 99
        case .habit:
            switch period {
            case .daily: 1
            case .weekly: 7
            case .monthly: 31
            }
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                if goal == nil {
                    Picker("Track", selection: $source) {
                        if !habits.isEmpty {
                            Section("Your habits") {
                                ForEach(habits) { habit in
                                    Text(habit.name).tag(GoalSource.habit(habit.id))
                                }
                            }
                        }
                        Section("Apple Health workouts") {
                            ForEach(WorkoutGoalKind.allCases) { kind in
                                Text(kind.title).tag(GoalSource.workout(kind))
                            }
                        }
                    }
                }
                Picker("Repeats", selection: $period) {
                    ForEach(GoalPeriod.allCases) { period in
                        Text(period.title).tag(period)
                    }
                }
                Stepper("Target: \(target)", value: $target, in: 1...maximumTarget)
                if let goal {
                    LabeledContent("Started", value: goal.startDate.formatted(date: .abbreviated, time: .omitted))
                    Button("Remove goal", role: .destructive) { confirmingRemoval = true }
                } else {
                    Text("This goal starts today.")
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle(goal == nil ? "Add goal" : "Edit goal")
            .onChange(of: maximumTarget) { _, maximum in target = min(target, maximum) }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save goal", action: save)
                }
            }
            .confirmationDialog("Remove this goal?", isPresented: $confirmingRemoval, titleVisibility: .visible) {
                Button("Remove goal", role: .destructive) {
                    guard let goal else { return }
                    finish { try store.remove(goal.id) }
                }
            }
            .alert("Couldn’t save your changes", isPresented: $saveFailed) {
                Button("OK", role: .cancel) {}
            }
        }
    }

    private func save() {
        var updated = goal ?? Goal(
            source: source, period: period, target: target, startDate: .now, startTimeZone: .current
        )
        updated.period = period
        updated.target = min(target, maximumTarget)
        finish { try store.save(updated) }
    }

    private func finish(_ action: () throws -> Void) {
        do {
            try action()
            dismiss()
        } catch {
            saveFailed = true
        }
    }
}
