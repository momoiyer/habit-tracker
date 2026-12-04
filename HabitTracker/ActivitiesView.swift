import SwiftUI

struct ActivitiesView: View {
    let store: HabitStore
    @State private var showingAdd = false
    @State private var pinFailed = false

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Activities")
                .font(.system(.largeTitle, design: .rounded, weight: .bold))
                .accessibilityAddTraits(.isHeader)
            if store.loadFailed {
                Text("Couldn’t load your activities.")
                Button("Try again", action: store.reload)
            } else {
                Button {
                    showingAdd = true
                } label: {
                    Label("Add activity", systemImage: "plus")
                        .frame(minHeight: 44)
                }
                .buttonStyle(.bordered)
                LazyVStack(alignment: .leading, spacing: 0) {
                    ForEach(store.allActivities) { activity in
                        activityRow(activity)
                    }
                }
                .padding(.horizontal, 14)
                .background(.background, in: RoundedRectangle(cornerRadius: 16))
            }
        }
        .sheet(isPresented: $showingAdd) {
            ActivityEditor(store: store, addingHabit: false)
        }
        .alert("Couldn’t update your pinned activities", isPresented: $pinFailed) {
            Button("OK", role: .cancel) {}
        }
    }

    private func activityRow(_ activity: Habit) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: activity.icon)
                .font(.body.weight(.semibold))
                .foregroundStyle(Color("AccentColor"))
                .frame(width: 24)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(activity.name)
                    .font(.headline)
                if activity.healthSource != nil {
                    Text("Apple Health · \(activity.unit.title)")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                } else {
                    Text("\(activity.increment.formatted()) \(activity.unit.shortLabel) per tap")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 4)
            if activity.healthSource == nil {
                Button {
                    do {
                        try store.setPinned(!activity.isPinned, for: activity.id)
                    } catch {
                        pinFailed = true
                    }
                } label: {
                    Image(systemName: activity.isPinned ? "pin.fill" : "pin")
                        .frame(minWidth: 44, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.borderless)
                .accessibilityLabel(activity.isPinned ? "Unpin \(activity.name)" : "Pin \(activity.name)")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 12)
    }
}

struct ActivityEditor: View {
    let store: HabitStore
    let addingHabit: Bool

    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var unit: ActivityUnit = .count
    @State private var increment = 1
    @State private var saveFailed = false

    private var incrementLimit: Int {
        switch unit {
        case .minutes: 1440
        case .steps: 50_000
        case .count, .servings: 100
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                TextField(addingHabit ? "Habit name" : "Activity name", text: $name)
                Picker("Unit", selection: $unit) {
                    ForEach(ActivityUnit.allCases, id: \.self) { unit in
                        Text(unit.title).tag(unit)
                    }
                }
                Stepper(value: $increment, in: 1...incrementLimit, step: unit == .steps ? 100 : 1) {
                    LabeledContent("Per tap", value: increment.formatted())
                }
                Text("Daily adds this amount when you tap Log.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                if saveFailed {
                    Text("Couldn’t save the activity. Try again.")
                }
            }
            .onChange(of: unit) { _, unit in
                switch unit {
                case .count, .servings: increment = 1
                case .minutes: increment = 10
                case .steps: increment = 1_000
                }
            }
            .navigationTitle(addingHabit ? "Add habit" : "Add activity")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(addingHabit ? "Pin habit" : "Save activity") {
                        do {
                            try store.add(name, unit: unit, increment: increment)
                            dismiss()
                        } catch {
                            saveFailed = true
                        }
                    }
                    .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }
}
