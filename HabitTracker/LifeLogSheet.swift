import SwiftUI

struct LifeSelection: Identifiable {
    let id = UUID()
    let date: Date
    var activity: Habit?
}

struct LifeLogSheet: View {
    let store: HabitStore
    let goals: GoalStore
    let date: Date
    let initial: Habit?
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Group {
                if let initial {
                    detail(initial)
                } else {
                    List {
                        ForEach(Habit.Category.allCases, id: \.self) { category in
                            let items = store.allActivities.filter { $0.isLifeLog && $0.category == category }
                            if category == .personal {
                                DisclosureGroup(category.rawValue) { links(items) }
                            } else if !items.isEmpty {
                                Section(category.rawValue) { links(items) }
                            }
                        }
                    }
                    .navigationTitle("Log activity")
                    .navigationBarTitleDisplayMode(.inline)
                    .safeAreaInset(edge: .top) {
                        Text(date.formatted(date: .complete, time: .omitted))
                            .font(.subheadline).foregroundStyle(.secondary)
                    }
                }
            }
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .tint(Color("AccentColor"))
    }

    private func links(_ items: [Habit]) -> some View {
        ForEach(items) { item in
            NavigationLink {
                detail(item)
            } label: {
                HStack {
                    Label { Text(item.name) } icon: { ActivityIcon(symbol: item.icon) }
                    Spacer()
                    if item.entries?[Habit.dayKey(for: date)] != nil {
                        Text(item.quantity(item.amount(on: date))).foregroundStyle(.secondary)
                    }
                }
            }
            .accessibilityLabel(item.name)
        }
    }

    private func detail(_ item: Habit) -> some View {
        LifeEntryView(store: store, goals: goals, date: date, original: item)
    }
}

private struct LifeEntryView: View {
    let store: HabitStore
    let goals: GoalStore
    let date: Date
    let original: Habit
    @State private var chosen: Int?
    @State private var editing: Int?
    @State private var failed = false
    @State private var showingGoal = false

    private var item: Habit { store.allActivities.first { $0.id == original.id } ?? original }
    private var values: [Int] { item.entries?[Habit.dayKey(for: date)] ?? [] }
    private var amount: Int { chosen ?? item.increment }
    private var drinks: Bool { item.unit == .halfDrinks }

    var body: some View {
        Form {
            Section(date.formatted(date: .complete, time: .omitted)) {
                Text(drinks && values.isEmpty ? "Not logged" : item.quantity(item.amount(on: date)))
                    .font(.title2.bold().monospacedDigit())
                    .accessibilityIdentifier("life-total")
                if item.unit == .minutes {
                    HStack {
                        ForEach([10, 15, 20, 30], id: \.self) { minutes in
                            Button("\(minutes)") { chosen = minutes }
                                .buttonStyle(.bordered)
                                .tint(amount == minutes ? Color("AccentColor") : .secondary)
                                .accessibilityLabel("\(minutes) minutes")
                        }
                    }
                }
                Stepper(item.quantity(amount), value: Binding(get: { amount }, set: { chosen = $0 }), in: 1...1440)
                Button(editing == nil ? "Add \(item.quantity(amount))" : "Save change") {
                    save(amount, at: editing)
                }
                .accessibilityIdentifier("life-add")
                if editing != nil {
                    Button("Cancel edit") { reset() }
                } else if drinks && values.isEmpty {
                    Button("No alcohol this day") { save(0) }
                }
            }

            if !values.isEmpty {
                Section("Entries") {
                    ForEach(Array(values.enumerated()), id: \.offset) { index, value in
                        HStack {
                            Button(item.quantity(value)) {
                                chosen = value
                                editing = index
                            }
                            .disabled(value == 0)
                            .accessibilityHint("Edit amount")
                            Spacer()
                            Button(role: .destructive) {
                                save(nil, at: index)
                            } label: {
                                Image(systemName: "trash").frame(width: 44, height: 44)
                            }
                            .accessibilityLabel("Remove \(item.quantity(value))")
                            .accessibilityIdentifier("life-remove")
                        }
                        .buttonStyle(.borderless)
                    }
                }
            }

            Section("Through this date") {
                summary(.weekly, title: "This week")
                summary(.monthly, title: "This month")
            }
            if drinks {
                Section("One Canadian standard drink") {
                    Text("341 mL of 5% beer, 142 mL of 12% wine or 43 mL of 40% spirits. Adjust in half drinks for different pours.")
                    Text("Only days with drinks count toward drinking days. Blank dates are unlogged.")
                }
            } else if item.supportsGoal && !goals.loadFailed && !goals.goals.contains(where: { $0.source == item.goalSource }) {
                Section {
                    Button("Add a goal") { showingGoal = true }
                } footer: {
                    if item.isClass {
                        Text("Start with 10 minutes daily. Longer classes count too.")
                    } else if item.unit == .minutes {
                        Text("A weekly target leaves room for longer sessions on quieter days.")
                    }
                }
            }
        }
        .navigationTitle(item.name)
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showingGoal) {
            GoalEditor(store: goals, habits: store.allActivities, goal: nil, activity: item)
        }
        .alert("Couldn’t save this entry", isPresented: $failed) { Button("OK", role: .cancel) {} }
    }

    private func summary(_ period: GoalPeriod, title: String) -> some View {
        let result = item.summary(period, through: date)
        return LabeledContent(title) {
            VStack(alignment: .trailing) {
                if drinks && result.loggedDays == 0 {
                    Text("Not logged")
                } else {
                    Text(item.quantity(result.amount))
                    Group {
                        if drinks {
                            Text("Drank on \(result.days) of \(result.loggedDays) logged \(result.loggedDays == 1 ? "day" : "days")")
                        } else {
                            Text("\(result.days) \(result.days == 1 ? "day" : "days")")
                        }
                    }
                    .font(.caption).foregroundStyle(.secondary)
                }
            }
        }
    }

    private func save(_ amount: Int?, at index: Int? = nil) {
        do {
            try store.record(item.id, on: date, amount: amount, replacing: index)
            reset()
        } catch {
            failed = true
        }
    }

    private func reset() {
        chosen = nil
        editing = nil
    }
}
