import SwiftUI

struct TodayView: View {
    let store: HabitStore
    let goals: GoalStore

    @AppStorage("usesDarkMode") private var usesDarkMode = false
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.scenePhase) private var scenePhase
    @State private var tab: AppTab = .daily
    @State private var selectedDay: Date?
    @State private var entryDate: EntryDate?
    @State private var refreshID = UUID()

    var body: some View {
        VStack(spacing: 0) {
            appHeader
            TimelineView(.everyMinute) { context in
                page(at: context.date)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            tabBar
        }
        .preferredColorScheme(usesDarkMode ? .dark : .light)
        .tint(Color("AccentColor"))
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active else { return }
            if store.loadFailed { store.reload() }
            if goals.loadFailed { goals.reload() }
        }
        .sheet(item: $entryDate) { entry in
            GoalEntrySheet(store: goals, habits: store.allActivities, date: entry.date)
        }
    }

    @ViewBuilder
    private func page(at now: Date) -> some View {
        switch tab {
        case .daily:
            pageScroll {
                daily(at: now)
            }
            .refreshable { refreshID = UUID() }
        case .activities:
            pageScroll {
                ActivitiesView(store: store)
            }
        case .goals:
            pageScroll {
                pageTitle("Goals")
                if store.loadFailed {
                    loadError
                } else {
                    GoalsSection(store: goals, habits: store.allActivities, now: now)
                }
            }
        case .settings:
            SettingsView()
        case .history:
            HistoryView(habits: store.allActivities, goals: goals.goals, entries: goals.entries)
        }
    }

    private func pageScroll<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 26, content: content)
                .frame(maxWidth: 520, alignment: .leading)
                .padding(24)
                .frame(maxWidth: .infinity)
        }
        .background(Color("AccentColor").opacity(0.08).ignoresSafeArea())
    }

    private func daily(at now: Date) -> some View {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: now)
        let day = min(selectedDay ?? today, today)
        let isToday = calendar.isDate(day, inSameDayAs: today)
        let evaluationDate = isToday ? now : (calendar.date(byAdding: .day, value: 1, to: day) ?? day)
            .addingTimeInterval(-1)

        return VStack(alignment: .leading, spacing: 26) {
            pageTitle(isToday ? "Today" : "Daily")

            trackingDatePicker(day: day, today: today, calendar: calendar)

            if store.loadFailed {
                loadError
            } else {
                dailyGoals(on: evaluationDate)
            }
        }
    }

    @ViewBuilder
    private func trackingDatePicker(day: Date, today: Date, calendar: Calendar) -> some View {
        let picker = DatePicker("Tracking date", selection: Binding(
            get: { day },
            set: { date in
                let normalized = calendar.startOfDay(for: date)
                selectedDay = normalized == today ? nil : normalized
            }
        ), in: ...today, displayedComponents: .date)
            .accessibilityIdentifier("daily-date")

        if dynamicTypeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 8) {
                Text("Tracking date")
                    .accessibilityHidden(true)
                picker
                    .labelsHidden()
                    .accessibilityLabel("Tracking date")
            }
        } else {
            picker
        }
    }

    private var loadError: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Couldn’t load your activities.")
            Button("Try again", action: store.reload)
        }
    }

    private func pageTitle(_ title: String) -> some View {
        Text(title)
            .font(.system(.largeTitle, design: .rounded, weight: .bold))
            .accessibilityAddTraits(.isHeader)
    }

    private var appHeader: some View {
        HStack {
            appMark
            Spacer()
            themeButton
        }
        .frame(maxWidth: 616)
        .padding(.horizontal, 24)
        .padding(.bottom, 4)
        .frame(maxWidth: .infinity)
        .background(.background)
    }

    private var appMark: some View {
        Canvas { context, size in
            let unit = size.width
            let plum = Color(red: 0.29, green: 0.20, blue: 0.47)
            context.stroke(
                Path(ellipseIn: CGRect(x: unit * 0.21, y: unit * 0.21, width: unit * 0.58, height: unit * 0.58)),
                with: .color(plum),
                lineWidth: unit * 0.035
            )
            let check = Path { path in
                path.move(to: CGPoint(x: unit * 0.36, y: unit * 0.51))
                path.addLine(to: CGPoint(x: unit * 0.46, y: unit * 0.61))
                path.addLine(to: CGPoint(x: unit * 0.64, y: unit * 0.41))
            }
            context.stroke(check, with: .color(plum), style: StrokeStyle(
                lineWidth: unit * 0.06, lineCap: .round, lineJoin: .round
            ))
        }
        .frame(width: 36, height: 36)
        .background(
            Color(red: 0.89, green: 0.84, blue: 0.98),
            in: RoundedRectangle(cornerRadius: 11)
        )
        .accessibilityHidden(true)
    }

    private var themeButton: some View {
        Button {
            usesDarkMode.toggle()
        } label: {
            Image(systemName: usesDarkMode ? "sun.max" : "moon")
                .font(.system(size: 20, weight: .semibold))
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .background(.background, in: Circle())
        .accessibilityLabel(usesDarkMode ? "Switch to light mode" : "Switch to dark mode")
        .accessibilityValue(colorScheme == .dark ? "Dark mode" : "Light mode")
        .accessibilityIdentifier("theme-toggle")
    }

    @ViewBuilder
    private func dailyGoals(on date: Date) -> some View {
        let active = GoalPeriod.allCases.flatMap { period in
            goals.goals.filter { $0.period == period && $0.isActive(on: date) }
        }
        let activities = store.allActivities
        if goals.loadFailed {
            Text("Couldn’t load your goals.")
                .foregroundStyle(.secondary)
            Button("Try again", action: goals.reload)
        } else if active.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                Text("No goals for this day")
                    .font(.headline)
                Text("Set a goal to see your progress here.")
                    .foregroundStyle(.secondary)
                Button("Go to Goals") { tab = .goals }
                    .buttonStyle(.bordered)
            }
        } else {
            GoalProgressSummary(
                goals: active, habits: activities, date: date, entries: goals.entries, refreshID: refreshID
            ) { progress in
                VStack(alignment: .leading, spacing: 12) {
                    ForEach(active) { goal in
                        goalCard(goal, activities: activities, progress: progress[goal.id])
                    }
                }
            }
            Button {
                entryDate = EntryDate(date: date)
            } label: {
                Label("Add manual entry", systemImage: "plus")
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.bordered)
            .accessibilityIdentifier("add-goal-entry")
        }
    }

    private func goalCard(_ goal: Goal, activities: [Habit], progress: Int?) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(goal.title(in: activities), systemImage: goal.icon(in: activities))
                .font(.headline)
                .accessibilityAddTraits(.isHeader)

            if let amount = progress {
                Text(progressLabel(amount, goal: goal))
                    .font(.title3.weight(.semibold).monospacedDigit())
                    .accessibilityIdentifier("goal-progress-\(goal.id.uuidString)")
                ProgressView(value: Double(min(amount, goal.target)), total: Double(goal.target))
                    .accessibilityHidden(true)
                if amount >= goal.target {
                    Label("Goal reached", systemImage: "checkmark.circle")
                        .foregroundStyle(.tint)
                } else {
                    Text("\(quantityLabel(goal.target - amount, goal: goal)) left")
                        .foregroundStyle(.secondary)
                }
            } else {
                Text("Target: \(quantityLabel(goal.target, goal: goal))")
                    .font(.title3.weight(.semibold).monospacedDigit())
                Text("No progress data yet")
                    .foregroundStyle(.secondary)
            }

            if goal.period != .daily {
                Text(goal.period.title)
                    .foregroundStyle(.secondary)
                    .font(.footnote)
            }
        }
        .font(.subheadline)
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.background, in: RoundedRectangle(cornerRadius: 16))
    }

    private func progressLabel(_ amount: Int, goal: Goal) -> String {
        let current = goal.source == .sleep ? quantityLabel(amount, goal: goal) : amount.formatted()
        return "\(current) of \(quantityLabel(goal.target, goal: goal))"
    }

    private func quantityLabel(_ amount: Int, goal: Goal) -> String {
        if goal.source == .sleep {
            return Duration.seconds(Int64(amount) * 60).formatted(
                .units(allowed: [.hours, .minutes], width: .abbreviated)
            )
        }
        return "\(amount.formatted()) \(goal.measureLabel(for: amount))"
    }

    private struct EntryDate: Identifiable {
        let date: Date
        var id: Date { date }
    }

    private var tabBar: some View {
        HStack(spacing: 0) {
            ForEach(AppTab.allCases) { destination in
                Button {
                    if destination == .daily {
                        selectedDay = nil
                    }
                    tab = destination
                } label: {
                    Image(systemName: destination.icon)
                        .font(.system(size: 20, weight: .semibold))
                        .frame(width: 46, height: 40)
                        .background(
                            tab == destination ? Color("AccentColor").opacity(0.15) : .clear,
                            in: Capsule()
                        )
                        .frame(maxWidth: .infinity, minHeight: 52)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .foregroundStyle(tab == destination ? Color("AccentColor") : .secondary)
                .accessibilityLabel(destination.title)
                .accessibilityAddTraits(tab == destination ? .isSelected : [])
                .accessibilityIdentifier("tab-\(destination.rawValue)")
            }
        }
        .padding(.horizontal, 10)
        .background(.regularMaterial)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Navigation")
    }
}

private struct GoalEntrySheet: View {
    let store: GoalStore
    let habits: [Habit]
    let date: Date

    @Environment(\.dismiss) private var dismiss
    @State private var selectedGoalID: Goal.ID?
    @State private var amount = ""
    @State private var updateFailed = false
    @State private var entryToRemove: GoalEntry?

    private var activeGoals: [Goal] {
        store.goals.filter { $0.isActive(on: date) }
    }

    private var selectedGoal: Goal? {
        activeGoals.first { $0.id == selectedGoalID }
    }

    private var entryAmount: Int? {
        guard let selectedGoal else { return nil }
        if selectedGoal.countsCompletedDays { return selectedGoalEntries.isEmpty ? 1 : nil }
        let trimmed = amount.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let value = Int(trimmed), value > 0, value <= 10_000_000 else { return nil }
        return value
    }

    private var selectedGoalEntries: [GoalEntry] {
        guard let selectedGoal else { return [] }
        return store.entries.filter {
            $0.goalID == selectedGoal.id && Calendar.current.isDate($0.day(), inSameDayAs: date)
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    LabeledContent("Date", value: date.formatted(date: .abbreviated, time: .omitted))
                    Picker("Goal", selection: $selectedGoalID) {
                        Text("Select a goal").tag(nil as Goal.ID?)
                        ForEach(activeGoals) { goal in
                            Text("\(goal.title(in: habits)) · \(goal.period.title) · \(goal.target.formatted()) \(goal.measureLabel)")
                                .tag(Optional(goal.id))
                        }
                    }
                    .accessibilityIdentifier("manual-entry-goal")

                    if let selectedGoal {
                        if selectedGoal.countsCompletedDays {
                            Text(selectedGoalEntries.isEmpty ? "Mark the day complete." : "This day is already marked complete.")
                                .foregroundStyle(.secondary)
                        } else {
                            LabeledContent("Amount (\(selectedGoal.measureLabel))") {
                                TextField("Amount", text: $amount)
                                    .keyboardType(.numberPad)
                                    .multilineTextAlignment(.trailing)
                                    .accessibilityIdentifier("manual-entry-amount")
                            }
                            Text(selectedGoal.usesDailyTotal
                                 ? "Enter the total for this day."
                                 : "This amount is added to your progress.")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                    }
                }

                if let selectedGoal, !selectedGoalEntries.isEmpty {
                    Section("Manual entries for this day") {
                        ForEach(selectedGoalEntries) { entry in
                            LabeledContent("\(entry.amount.formatted()) \(selectedGoal.measureLabel)") {
                                Button("Remove", role: .destructive) { entryToRemove = entry }
                                    .buttonStyle(.borderless)
                                    .accessibilityLabel("Remove entry of \(entry.amount.formatted()) \(selectedGoal.measureLabel)")
                            }
                        }
                    }
                }
            }
            .navigationTitle("Manual entry")
            .navigationBarTitleDisplayMode(.inline)
            .onChange(of: selectedGoalID) { _, _ in amount = "" }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save)
                        .disabled(entryAmount == nil)
                        .accessibilityIdentifier("save-goal-entry")
                }
            }
            .confirmationDialog(
                "Remove this entry?",
                isPresented: Binding(get: { entryToRemove != nil }, set: { if !$0 { entryToRemove = nil } }),
                presenting: entryToRemove
            ) { entry in
                Button("Remove entry", role: .destructive) { remove(entry) }
            }
            .alert("Couldn’t update the entry", isPresented: $updateFailed) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("Try again.")
            }
        }
    }

    private func save() {
        guard let selectedGoal, let entryAmount else { return }
        do {
            try store.addEntry(goal: selectedGoal, amount: entryAmount, date: date)
            dismiss()
        } catch {
            updateFailed = true
        }
    }

    private func remove(_ entry: GoalEntry) {
        do {
            try store.removeEntry(entry.id)
            entryToRemove = nil
        } catch {
            updateFailed = true
        }
    }
}

private enum AppTab: String, CaseIterable, Identifiable {
    case daily, activities, goals, settings, history

    var id: Self { self }
    var title: String { rawValue.capitalized }

    var icon: String {
        switch self {
        case .daily: "checklist"
        case .activities: "square.grid.2x2"
        case .goals: "target"
        case .settings: "gearshape"
        case .history: "calendar"
        }
    }
}
