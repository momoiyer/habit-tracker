import SwiftUI

struct GoalEditor: View {
    let store: GoalStore
    let habits: [Habit]
    let goal: Goal?

    @Environment(\.dismiss) private var dismiss
    @State private var source: GoalSource
    @State private var period: GoalPeriod
    @State private var target: Int
    @State private var measure: ActivityUnit
    @State private var saveFailed = false
    @State private var confirmingRemoval = false

    init(store: GoalStore, habits: [Habit], goal: Goal?, activity: Habit? = nil) {
        self.store = store
        self.habits = habits
        self.goal = goal
        let selected = activity ?? habits.first(where: { $0.supportsGoal })
        let source = goal?.source ?? selected?.goalSource ?? .workout(.anyWorkout)
        let suggestion = selected?.isLifeLog == true ? selected : nil
        _source = State(initialValue: source)
        _measure = State(initialValue: goal?.measure ?? Self.units(for: source, habits: habits).first ?? .count)
        _period = State(initialValue: goal?.period ?? suggestion?.suggestedPeriod ?? .daily)
        _target = State(initialValue: goal?.target ?? suggestion.map { $0.suggestedAmount(for: $0.suggestedPeriod) } ?? 1)
    }

    private var availableUnits: [ActivityUnit] {
        if let goal {
            if case .habit = goal.source { return [goal.measure] }
            if store.entries.contains(where: { $0.goalID == goal.id }) { return [goal.measure] }
        }
        return Self.units(for: source, habits: habits)
    }

    private static func units(for source: GoalSource, habits: [Habit]) -> [ActivityUnit] {
        switch source {
        case .workout:
            let preferred = habits.first { $0.goalSource == source }?.unit ?? .count
            return preferred == .minutes ? [.minutes, .count] : [.count, .minutes]
        case .steps:
            return [.steps]
        case .sleep:
            return [.minutes]
        case .habit(let id):
            return [habits.first { $0.id == id }?.unit ?? .count]
        }
    }

    private var options: [(source: GoalSource, name: String)] {
        let activities = habits.filter { $0.supportsGoal }.map { (source: $0.goalSource, name: $0.name) }
        let legacyWorkouts = WorkoutGoalKind.allCases.filter { kind in
            !activities.contains { $0.source == .workout(kind) }
        }.map { (source: GoalSource.workout($0), name: $0.title) }
        return activities + legacyWorkouts
    }

    private var tracksChecklist: Bool {
        guard case .habit(let id) = source else { return false }
        return habits.first(where: { $0.id == id }).map { $0.isChecklist || $0.isNightBrushing } == true
    }

    private var maximumTarget: Int {
        guard goal?.countsCompletedDays == true else { return 10_000_000 }
        switch period {
        case .daily: return 1
        case .weekly: return 7
        case .monthly: return 31
        }
    }

    private var suggestedTarget: Int {
        if let item = habits.first(where: { $0.goalSource == source && $0.isLifeLog }) {
            return item.suggestedAmount(for: period)
        }
        if measure == .steps { return 10_000 }
        if source == .sleep { return 480 }
        if measure == .count { return 1 }
        return habits.first { $0.goalSource == source }?.increment ?? (measure == .minutes ? 15 : 1)
    }

    var body: some View {
        NavigationStack {
            Form {
                if goal == nil {
                    Picker("Track", selection: $source) {
                        ForEach(options, id: \.source) { option in
                            Text(option.name).tag(option.source)
                        }
                    }
                }
                if tracksChecklist {
                    Text("This activity is a checklist item in Daily.")
                        .foregroundStyle(.secondary)
                } else {
                    Picker("Repeats", selection: $period) {
                        ForEach(GoalPeriod.allCases) { period in
                            Text(period.title).tag(period)
                        }
                    }
                    if availableUnits.count > 1 {
                        Picker("Unit", selection: $measure) {
                            ForEach(availableUnits) { unit in
                                Text(unit.title).tag(unit)
                            }
                        }
                    } else {
                        LabeledContent("Unit", value: goal?.countsCompletedDays == true ? "Days" : measure.title)
                    }
                    LabeledContent("Target") {
                        TextField("Target", value: $target, format: .number)
                            .keyboardType(.numberPad)
                            .multilineTextAlignment(.trailing)
                            .accessibilityIdentifier("goal-target")
                    }
                    Button("Use suggested target: \(suggestedTarget.formatted()) \(goal?.countsCompletedDays == true ? "days" : measure.shortLabel)") {
                        target = suggestedTarget
                    }
                }
                if let goal {
                    if goal.includesPastDates == true {
                        LabeledContent("Coverage", value: "Past dates included")
                    } else {
                        LabeledContent("Started", value: goal.startDate.formatted(date: .abbreviated, time: .omitted))
                    }
                    Button("Remove goal", role: .destructive) { confirmingRemoval = true }
                } else {
                    Text("This goal starts today.")
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle(goal == nil ? "Add goal" : "Edit goal")
            .onChange(of: source) { _, _ in
                measure = availableUnits.first ?? .count
                if let item = habits.first(where: { $0.goalSource == source && $0.isLifeLog }) {
                    period = item.suggestedPeriod
                }
                target = suggestedTarget
            }
            .onChange(of: maximumTarget) { _, maximum in target = min(target, maximum) }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    if tracksChecklist {
                        Button("Done") { dismiss() }
                    } else {
                        Button("Save goal", action: save)
                            .disabled(target < 1 || target > maximumTarget)
                    }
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
        updated.target = target
        if goal == nil || goal?.unit != nil || measure != goal?.measure {
            updated.unit = measure
        }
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
