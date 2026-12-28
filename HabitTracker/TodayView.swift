import SwiftUI

struct TodayView: View {
    let store: HabitStore
    let goals: GoalStore

    @AppStorage("usesDarkMode") private var usesDarkMode = false
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.scenePhase) private var scenePhase
    @State private var tab: AppTab = .daily
    @State private var selectedDay: Date?
    @State private var lifeLog: LifeSelection?
    @State private var entrySelection: EntrySelection?
    @State private var checklistUpdateFailed = false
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
        .sheet(item: $lifeLog) { selection in
            LifeLogSheet(store: store, goals: goals, date: selection.date, initial: selection.activity)
        }
        .sheet(item: $entrySelection) { entry in
            GoalEntrySheet(store: goals, habits: store.allActivities, date: entry.date, goal: entry.goal)
        }
        .alert("Couldn’t update the checklist", isPresented: $checklistUpdateFailed) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Try again.")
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
            HStack {
                pageTitle(isToday ? "Today" : "Daily")
                Spacer()
                Button {
                    lifeLog = LifeSelection(date: day)
                } label: {
                    Label("Log activity", systemImage: "plus")
                        .font(.subheadline.weight(.semibold))
                        .frame(minHeight: 32)
                }
                .buttonStyle(.bordered)
                .disabled(store.loadFailed)
                .accessibilityIdentifier("life-log")
            }

            trackingDatePicker(day: day, today: today, calendar: calendar)

            if store.loadFailed {
                loadError
            } else {
                dailyGoals(on: evaluationDate)
                checklist(on: day)
            }
        }
    }

    private func trackingDatePicker(day: Date, today: Date, calendar: Calendar) -> some View {
        DailyDateNavigator(selection: Binding(
            get: { day },
            set: { date in
                let normalized = calendar.startOfDay(for: date)
                selectedDay = normalized == today ? nil : normalized
            }
        ), today: today, calendar: calendar)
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
        let activities = store.allActivities
        let checklistSources = Set(activities.filter { $0.isChecklist || $0.isNightBrushing }.map(\.goalSource))
        let active = GoalPeriod.allCases.flatMap { period in
            goals.goals.filter {
                $0.period == period && $0.isActive(on: date) && !checklistSources.contains($0.source)
            }
        }
        if goals.loadFailed {
            Text("Couldn’t load your goals.")
                .foregroundStyle(.secondary)
            Button("Try again", action: goals.reload)
        } else if active.isEmpty {
            if checklistSources.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text("No goals for this day")
                        .font(.headline)
                    Button("Go to Goals") { tab = .goals }
                        .buttonStyle(.bordered)
                }
            }
        } else {
            GoalProgressSummary(
                goals: active, habits: activities, date: date, entries: goals.entries, refreshID: refreshID
            ) { progress in
                ForEach(["Auto tracking", "Manual goals"], id: \.self) { group in
                    let rows = active.filter { goal in
                        if case .habit = goal.source { return group == "Manual goals" }
                        return group == "Auto tracking"
                    }
                    if !rows.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(group).font(.headline).accessibilityAddTraits(.isHeader)
                            VStack(spacing: 0) {
                                ForEach(rows) { goal in
                                    goalRow(goal, activities: activities, date: date, progress: progress[goal.id])
                                    if goal.id != rows.last?.id { Divider().padding(.horizontal, 12) }
                                }
                            }
                            .background(.background, in: RoundedRectangle(cornerRadius: 14))
                        }
                    }
                }
            }
        }
    }

    private func goalRow(_ goal: Goal, activities: [Habit], date: Date, progress: Int?) -> some View {
        let title = goal.title(in: activities)
        let amount = progress.map { progressLabel($0, goal: goal) }
            ?? "Target: \(quantityLabel(goal.target, goal: goal))"
        let status = goalStatus(goal, progress: progress)
        return Button {
            if let activity = activities.first(where: { $0.goalSource == goal.source && $0.isLifeLog }) {
                lifeLog = LifeSelection(date: date, activity: activity)
            } else {
                entrySelection = EntrySelection(date: date, goal: goal)
            }
        } label: {
            HStack(alignment: .center, spacing: 10) {
                VStack(alignment: .leading, spacing: 5) {
                    ViewThatFits(in: .horizontal) {
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            goalLabel(title, icon: goal.icon(in: activities))
                                .font(.subheadline.weight(.semibold))
                                .fixedSize(horizontal: true, vertical: false)
                            Spacer(minLength: 0)
                            Text(amount)
                                .font(.subheadline.monospacedDigit())
                                .fixedSize(horizontal: true, vertical: false)
                        }
                        VStack(alignment: .leading, spacing: 2) {
                            goalLabel(title, icon: goal.icon(in: activities))
                                .font(.subheadline.weight(.semibold))
                            Text(amount)
                                .font(.subheadline.monospacedDigit())
                        }
                    }
                    if let progress {
                        ProgressView(value: Double(min(progress, goal.target)), total: Double(goal.target))
                            .accessibilityHidden(true)
                    }
                    Text(status)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityValue("\(amount), \(status)")
        .accessibilityHint("Opens manual entry.")
        .accessibilityIdentifier("log-goal-\(title)")
    }

    private func goalLabel(_ title: String, icon: String) -> some View {
        Label {
            Text(title)
        } icon: {
            ActivityIcon(symbol: icon)
        }
    }

    private func goalStatus(_ goal: Goal, progress: Int?) -> String {
        let status: String
        if let progress {
            status = progress >= goal.target ? "Goal reached" : "\(quantityLabel(goal.target - progress, goal: goal)) left"
        } else {
            status = "No progress data yet"
        }
        return goal.period == .daily ? status : "\(goal.period.title) · \(status)"
    }

    @ViewBuilder
    private func checklist(on date: Date) -> some View {
        let activities = Habit.visibleCatalog(store.allActivities).filter(\.isChecklist)
        if !activities.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                Text("Checklist")
                    .font(.headline)
                    .accessibilityAddTraits(.isHeader)

                VStack(spacing: 0) {
                    ForEach(activities) { activity in
                        checklistRow(activity, date: date)
                        if activity.id != activities.last?.id { Divider().padding(.horizontal, 12) }
                    }
                }
                .background(.background, in: RoundedRectangle(cornerRadius: 14))
            }
        }
    }

    private func checklistRow(_ activity: Habit, date: Date) -> some View {
        let checked = activity.isChecked(on: date, entries: goals.entries, variants: store.allActivities)
        return Button {
            do {
                try store.setChecked(!checked, for: activity.id, on: date)
            } catch {
                checklistUpdateFailed = true
            }
        } label: {
            HStack(spacing: 10) {
                Label {
                    Text(activity.name)
                } icon: {
                    ActivityIcon(symbol: activity.icon)
                }
                .font(.subheadline)
                Spacer(minLength: 0)
                Image(systemName: checked ? "checkmark.circle.fill" : "circle")
                    .font(.body)
                    .foregroundStyle(checked ? Color("AccentColor") : Color.secondary)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(activity.name)
        .accessibilityValue(checked ? "Done" : "Not done")
        .accessibilityIdentifier("checklist-\(activity.name)")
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

    private struct EntrySelection: Identifiable {
        let date: Date
        let goal: Goal
        var id: Goal.ID { goal.id }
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
    let goal: Goal

    @Environment(\.dismiss) private var dismiss
    @FocusState private var amountFocused: Bool
    @State private var amount = ""
    @State private var updateFailed = false
    @State private var entryToEdit: GoalEntry?
    @State private var entryToRemove: GoalEntry?

    private var entryAmount: Int? {
        if goal.countsCompletedDays { return goalEntries.isEmpty ? 1 : nil }
        let trimmed = amount.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let value = Int(trimmed), value > 0, value <= 10_000_000 else { return nil }
        return value
    }

    private var goalEntries: [GoalEntry] {
        store.entries.filter {
            $0.goalID == goal.id && Calendar.current.isDate($0.day(), inSameDayAs: date)
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    LabeledContent("Date", value: date.formatted(date: .abbreviated, time: .omitted))

                    if goal.countsCompletedDays {
                        Text(goalEntries.isEmpty ? "Mark the day complete." : "This day is already marked complete.")
                            .foregroundStyle(.secondary)
                    } else {
                        LabeledContent("Amount (\(goal.measureLabel))") {
                            TextField("Amount", text: $amount)
                                .keyboardType(.numberPad)
                                .multilineTextAlignment(.trailing)
                                .focused($amountFocused)
                                .accessibilityIdentifier("manual-entry-amount")
                        }
                        Text(entryHelp)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }

                if !goalEntries.isEmpty {
                    Section("Manual entries for this day") {
                        ForEach(goalEntries) { entry in
                            LabeledContent("\(entry.amount.formatted()) \(goal.measureLabel(for: entry.amount))") {
                                HStack {
                                    if !goal.countsCompletedDays {
                                        Button("Edit") {
                                            entryToEdit = entry
                                            amount = String(entry.amount)
                                            amountFocused = true
                                        }
                                        .buttonStyle(.borderless)
                                        .accessibilityLabel("Edit entry of \(entry.amount.formatted()) \(goal.measureLabel(for: entry.amount))")
                                    }
                                    Button("Remove", role: .destructive) { entryToRemove = entry }
                                        .buttonStyle(.borderless)
                                        .accessibilityLabel("Remove entry of \(entry.amount.formatted()) \(goal.measureLabel(for: entry.amount))")
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle(goal.title(in: habits))
            .navigationBarTitleDisplayMode(.inline)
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

    private var entryHelp: String {
        if entryToEdit != nil { return "Update this entry’s amount." }
        return goal.usesDailyTotal ? "Enter the total for this day." : "This amount is added to your progress."
    }

    private func save() {
        guard let entryAmount else { return }
        do {
            if let entryToEdit {
                try store.updateEntry(entryToEdit.id, amount: entryAmount)
            } else {
                try store.addEntry(goal: goal, amount: entryAmount, date: date)
            }
            dismiss()
        } catch {
            updateFailed = true
        }
    }

    private func remove(_ entry: GoalEntry) {
        do {
            try store.removeEntry(entry.id)
            if entryToEdit?.id == entry.id {
                entryToEdit = nil
                amount = ""
            }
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
