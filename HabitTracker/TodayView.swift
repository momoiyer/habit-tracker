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
    @State private var showingAddHabit = false
    @State private var updateFailed = false

    var body: some View {
        TimelineView(.everyMinute) { context in
            page(at: context.date)
                .safeAreaInset(edge: .bottom, spacing: 0) {
                    tabBar
                }
        }
        .preferredColorScheme(usesDarkMode ? .dark : .light)
        .tint(Color("AccentColor"))
        .onChange(of: scenePhase) { _, phase in
            if phase == .active && store.loadFailed { store.reload() }
        }
        .sheet(isPresented: $showingAddHabit) {
            ActivityEditor(store: store, addingHabit: true)
        }
        .alert("Couldn’t update this activity", isPresented: $updateFailed) {
            Button("OK", role: .cancel) {}
        }
    }

    @ViewBuilder
    private func page(at now: Date) -> some View {
        switch tab {
        case .daily:
            pageScroll {
                daily(at: now)
            }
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
            HistoryView(habits: store.allActivities)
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
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(day, format: dynamicTypeSize.isAccessibilitySize
                         ? .dateTime.weekday(.abbreviated).month(.abbreviated).day()
                         : .dateTime.weekday(.wide).month(.wide).day())
                        .foregroundStyle(.secondary)
                    pageTitle(isToday ? "Today" : "Daily")
                }
                Spacer(minLength: 0)
                themeButton
            }

            trackingDatePicker(day: day, today: today, calendar: calendar)

            if store.loadFailed {
                loadError
            } else {
                habitsSection(day: day, evaluationDate: evaluationDate)
                automaticGoals(on: evaluationDate)
            }

            AppleHealthSection(date: day, isToday: isToday)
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

    private func habitsSection(day: Date, evaluationDate: Date) -> some View {
        let activities = store.allActivities.filter { habit in
            habit.healthSource == nil && (
                habit.isPinned || habit.hasEntry(on: day) || !activeGoals(for: habit, on: evaluationDate).isEmpty
            )
        }
        return VStack(alignment: .leading, spacing: 12) {
            Text("Your activities")
                .font(.title2.weight(.semibold))
                .accessibilityAddTraits(.isHeader)
            if activities.isEmpty {
                Text("Add a habit or create a goal to start tracking.")
                    .foregroundStyle(.secondary)
            }
            ForEach(activities) { habit in
                activityRow(habit, day: day, goals: activeGoals(for: habit, on: evaluationDate),
                            evaluationDate: evaluationDate)
            }
            Button {
                showingAddHabit = true
            } label: {
                Label("Add habit", systemImage: "plus")
                    .frame(minHeight: 44)
            }
            .buttonStyle(.bordered)
        }
    }

    @ViewBuilder
    private func automaticGoals(on date: Date) -> some View {
        let active = goals.goals.filter { goal in
            switch goal.source {
            case .habit: false
            case .workout, .steps: goal.workoutWindow(on: date) != nil
            }
        }
        if !active.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                Text("Automatic goals")
                    .font(.title2.weight(.semibold))
                    .accessibilityAddTraits(.isHeader)
                ForEach(active) { goal in
                    let activity = store.allActivities.first { $0.goalSource == goal.source }
                    VStack(alignment: .leading, spacing: 5) {
                        Label(activity?.name ?? automaticGoalTitle(goal.source),
                              systemImage: activity?.icon ?? "heart")
                            .font(.headline)
                        Text("\(goal.target.formatted()) \(goal.measureLabel) · \(goal.period.title)")
                            .font(.subheadline)
                        Text("Tracked by Apple Health")
                            .font(.footnote)
                    }
                    .foregroundStyle(.primary)
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(.background, in: RoundedRectangle(cornerRadius: 16))
                }
            }
        }
    }

    private func automaticGoalTitle(_ source: GoalSource) -> String {
        switch source {
        case .workout(let kind): kind.title
        case .steps: "Steps"
        case .habit: "Activity"
        }
    }

    private func activeGoals(for habit: Habit, on date: Date) -> [Goal] {
        goals.goals.filter { $0.source == .habit(habit.id) && $0.habitWindow(on: date) != nil }
    }

    private func activityRow(_ habit: Habit, day: Date, goals: [Goal], evaluationDate: Date) -> some View {
        let amount = habit.amount(on: day)
        let done = amount > 0
        let canLogMore = habit.unit != .count || habit.increment > 1 || goals.contains { $0.target > 1 }
        return ViewThatFits(in: .horizontal) {
            HStack(alignment: .center, spacing: 12) {
                activityDetail(habit, amount: amount, goals: goals, evaluationDate: evaluationDate)
                    .fixedSize(horizontal: true, vertical: false)
                Spacer(minLength: 0)
                activityActions(habit, day: day, done: done, canLogMore: canLogMore)
            }
            VStack(alignment: .leading, spacing: 4) {
                activityDetail(habit, amount: amount, goals: goals, evaluationDate: evaluationDate)
                activityActions(habit, day: day, done: done, canLogMore: canLogMore)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(.background, in: RoundedRectangle(cornerRadius: 16))
    }

    private func activityDetail(_ habit: Habit, amount: Int, goals: [Goal], evaluationDate: Date) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Label(habit.name, systemImage: habit.icon)
                .font(.headline)
            if amount > 0 {
                if habit.unit == .count && amount == 1 {
                    Label("Done", systemImage: "checkmark")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                } else {
                    Text("\(amount.formatted()) \(habit.unit.shortLabel) logged")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
            ForEach(goals) { goal in
                Text("\(goal.habitProgress(habit, on: evaluationDate)) of \(goal.target) \(goal.measureLabel) · \(goal.period.title)")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func activityActions(_ habit: Habit, day: Date, done: Bool, canLogMore: Bool) -> some View {
        let dayKey = Habit.dayKey(for: day)
        return HStack(spacing: 8) {
            if !done || canLogMore {
                Button {
                    updateActivity {
                        try store.logIncrement(for: habit.id, day: dayKey)
                    }
                } label: {
                    Text(habit.unit == .count && habit.increment == 1 ? "Log" : "+\(habit.increment.formatted()) \(habit.unit.shortLabel)")
                        .frame(minWidth: 44, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.borderless)
                .accessibilityLabel("Log \(habit.name)")
                .accessibilityHint("Adds \(habit.increment.formatted()) \(habit.unit.shortLabel)")
            }
            if done {
                Button {
                    updateActivity {
                        try store.undoIncrement(for: habit.id, day: dayKey)
                    }
                } label: {
                    Image(systemName: "arrow.uturn.backward")
                        .frame(minWidth: 44, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.borderless)
                .accessibilityLabel("Undo \(habit.name)")
            }
        }
    }

    private func updateActivity(_ operation: () throws -> Void) {
        do {
            try operation()
        } catch {
            updateFailed = true
        }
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
