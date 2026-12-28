import SwiftUI

struct ActivitiesView: View {
    let store: HabitStore
    @State private var selection: EditorSelection?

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
                    selection = EditorSelection(activity: nil)
                } label: {
                    Label("Add activity", systemImage: "plus")
                        .frame(minHeight: 44)
                }
                .buttonStyle(.bordered)
                .accessibilityIdentifier("add-activity")

                let catalog = Habit.visibleCatalog(store.allActivities)
                ForEach(Habit.Category.allCases, id: \.self) { category in
                    let items = catalog.filter { $0.category == category }
                    if !items.isEmpty {
                        if category == .personal {
                            DisclosureGroup(category.rawValue) { rows(items) }
                        } else {
                            Text(category.rawValue).font(.headline)
                            rows(items)
                        }
                    }
                }
            }
        }
        .sheet(item: $selection) { selection in
            ActivityEditor(store: store, activity: selection.activity)
        }
    }

    private func rows(_ items: [Habit]) -> some View {
        VStack(spacing: 0) {
            ForEach(items) { activity in activityRow(activity) }
        }
        .padding(.horizontal, 14)
        .background(.background, in: RoundedRectangle(cornerRadius: 16))
    }

    private func activityRow(_ activity: Habit) -> some View {
        Button {
            selection = EditorSelection(activity: activity)
        } label: {
            HStack(spacing: 12) {
                ActivityIcon(symbol: activity.icon)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(Color("AccentColor"))
                    .frame(width: 24)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 4) {
                    Text(activity.name)
                        .font(.headline)
                    Text(activity.isChecklist ? "Checklist" : activity.unit.title)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 4)
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
            }
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .padding(.vertical, 8)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Edit \(activity.name)")
        .accessibilityValue(activity.isChecklist ? "Checklist" : activity.unit.title)
    }

    private struct EditorSelection: Identifiable {
        let id = UUID()
        let activity: Habit?
    }
}

private struct ActivityEditor: View {
    let store: HabitStore
    let activity: Habit?

    @Environment(\.dismiss) private var dismiss
    @State private var name: String
    @State private var trackingMode: TrackingMode
    @State private var unit: ActivityUnit
    @State private var increment: Int
    @State private var icon: String
    @State private var saveFailed = false

    init(store: HabitStore, activity: Habit?) {
        self.store = store
        self.activity = activity
        _name = State(initialValue: activity?.name ?? "")
        _trackingMode = State(initialValue: activity?.isChecklist == true ? .checklist : .measured)
        _unit = State(initialValue: activity?.unit ?? .count)
        _increment = State(initialValue: activity?.increment ?? 1)
        _icon = State(initialValue: activity?.icon ?? "sparkle")
    }

    private var incrementLimit: Int {
        switch unit {
        case .minutes: 1440
        case .steps: 50_000
        case .count, .servings, .halfDrinks: 100
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                TextField("Activity name", text: $name)
                    .accessibilityIdentifier("activity-name")
                NavigationLink {
                    ActivityIconPicker(selection: $icon)
                } label: {
                    LabeledContent("Icon") {
                        ActivityIcon(symbol: icon)
                            .foregroundStyle(Color("AccentColor"))
                    }
                }
                .accessibilityValue(ActivityIconPicker.name(for: icon))
                .accessibilityIdentifier("activity-icon-picker")

                if activity?.isLifeLog == true {
                    LabeledContent("Unit", value: unit.title)
                    Text("Use Log activity in Daily to add or change entries.")
                } else if activity?.healthSource != nil {
                    LabeledContent("Unit", value: unit.title)
                    Text("Apple Health supplies measurements for this activity.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                } else {
                    Section {
                        Picker("Tracking mode", selection: $trackingMode) {
                            ForEach(TrackingMode.allCases) { mode in
                                Text(mode.rawValue).tag(mode)
                            }
                        }
                        .accessibilityIdentifier("activity-tracking-mode")
                    } footer: {
                        if trackingMode == .checklist {
                            Text("Check it off in Daily. It resets each day.")
                        }
                    }
                    if trackingMode == .measured {
                        manualFields
                    }
                }

                if saveFailed {
                    Text("Couldn’t save the activity. Try again.")
                }
            }
            .onChange(of: unit) { _, unit in
                switch unit {
                case .count, .servings, .halfDrinks: increment = 1
                case .minutes: increment = 10
                case .steps: increment = 1_000
                }
            }
            .navigationTitle(activity == nil ? "Add activity" : "Edit activity")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save)
                        .accessibilityIdentifier("save-activity")
                        .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }

    private var manualFields: some View {
        Section {
            if activity?.hasHistory == true {
                LabeledContent("Unit", value: unit.title)
            } else {
                Picker("Unit", selection: $unit) {
                    ForEach(ActivityUnit.allCases.filter { $0 != .halfDrinks }) { unit in
                        Text(unit.title).tag(unit)
                    }
                }
            }
            Stepper(value: $increment, in: 1...incrementLimit, step: unit == .steps ? 100 : 1) {
                LabeledContent("Default amount", value: increment.formatted())
            }
        } footer: {
            if activity?.hasHistory == true {
                Text("This activity already has entries in \(unit.shortLabel). Add a new activity to track a different unit.")
            }
        }
    }

    private enum TrackingMode: String, CaseIterable, Identifiable {
        case checklist = "Checklist"
        case measured = "Measured"

        var id: Self { self }
    }

    private func save() {
        do {
            if let activity {
                try store.updateActivity(
                    id: activity.id, name: name, unit: unit, increment: increment, icon: icon,
                    checklist: trackingMode == .checklist
                )
            } else {
                try store.add(
                    name, unit: unit, increment: increment, icon: icon, checklist: trackingMode == .checklist
                )
            }
            dismiss()
        } catch {
            saveFailed = true
        }
    }
}

private struct ActivityIconPicker: View {
    @Binding var selection: String
    @Environment(\.dismiss) private var dismiss

    private static let choices: [(symbol: String, name: String)] = [
        (ActivityIcon.tooth, "Tooth"),
        ("sparkle", "Sparkle"), ("figure.yoga", "Yoga"), ("figure.walk", "Walk"),
        ("figure.walk.treadmill", "Treadmill"), ("shoeprints.fill", "Footprints"),
        ("figure.run", "Run"), ("figure.hiking", "Hiking"), ("bicycle", "Bicycle"),
        ("figure.indoor.cycle", "Spin bike"), ("figure.outdoor.cycle", "Outdoor cycling"),
        ("dumbbell", "Strength"), ("figure.strengthtraining.traditional", "Weight training"),
        ("figure.elliptical", "Elliptical"), ("figure.rower", "Rowing"),
        ("figure.stair.stepper", "Stair stepper"), ("figure.pool.swim", "Swimming"),
        ("figure.cooldown", "Stretch"), ("figure.mind.and.body", "Mind and body"),
        ("brain.head.profile", "Meditation"),
        ("pill", "Outline pill"), ("pill.fill", "Filled pill"), ("cross.case", "Medicine"),
        ("drop", "Water"), ("drop.circle", "Water drop"), ("waterbottle", "Bottle"),
        ("waterbottle.fill", "Filled bottle"), ("cup.and.saucer", "Coffee cup"),
        ("mug", "Mug"), ("fork.knife", "Meal"), ("carrot", "Vegetables"),
        ("book.closed", "Book"), ("pencil", "Pencil"), ("shower", "Shower"),
        ("heart", "Heart"), ("moon.zzz", "Sleep"), ("bed.double", "Bed"),
        ("sun.max", "Sun"), ("alarm", "Reminder"), ("timer", "Timer"),
        ("leaf", "Leaf"), ("music.note", "Music"), ("flame", "Flame")
    ]

    static func name(for symbol: String) -> String {
        choices.first { $0.symbol == symbol }?.name ?? "Custom icon"
    }

    var body: some View {
        ScrollView {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 60), spacing: 12)], spacing: 12) {
                ForEach(Self.choices, id: \.symbol) { choice in
                    Button {
                        selection = choice.symbol
                        dismiss()
                    } label: {
                        ActivityIcon(symbol: choice.symbol)
                            .font(.title3.weight(.semibold))
                            .foregroundStyle(Color("AccentColor"))
                            .frame(maxWidth: .infinity, minHeight: 56)
                            .background(
                                Color("AccentColor").opacity(selection == choice.symbol ? 0.20 : 0.07),
                                in: RoundedRectangle(cornerRadius: 12)
                            )
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(choice.name)
                    .accessibilityIdentifier("activity-icon-\(choice.symbol)")
                    .accessibilityAddTraits(selection == choice.symbol ? .isSelected : [])
                }
            }
            .padding(20)
        }
        .navigationTitle("Choose an icon")
        .navigationBarTitleDisplayMode(.inline)
    }
}
