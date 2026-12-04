import SwiftUI

struct TodayView: View {
    let store: HabitStore
    let goals: GoalStore
    @AppStorage("usesDarkMode") private var usesDarkMode = false
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.scenePhase) private var scenePhase
    @State private var showingAdd = false
    @State private var name = ""
    @State private var addFailed = false
    @State private var updateFailed = false

    var body: some View {
        TimelineView(.everyMinute) { context in
            let day = Habit.dayKey(for: context.date)
            NavigationStack {
                ScrollView {
                    VStack(alignment: .leading, spacing: 28) {
                        HStack(alignment: .top, spacing: 12) {
                            VStack(alignment: .leading, spacing: 6) {
                                Text(context.date, format: .dateTime.weekday(.wide).month(.wide).day())
                                    .foregroundStyle(.secondary)
                                Text("Today")
                                    .font(.system(.largeTitle, design: .rounded, weight: .bold))
                                    .accessibilityAddTraits(.isHeader)
                            }
                            Spacer(minLength: 0)
                            themeButton
                        }
                        if store.loadFailed {
                            Text("Couldn’t load your habits.")
                            Button("Try again", action: store.reload)
                        } else {
                            habitsSection(day: day)
                        }
                        GoalsSection(store: goals, habits: store.habits, now: context.date)
                        AppleHealthSection(today: Calendar.current.startOfDay(for: context.date))
                    }
                    .frame(maxWidth: 520, alignment: .leading)
                    .padding(24)
                    .frame(maxWidth: .infinity)
                }
                .background(Color("AccentColor").opacity(0.08).ignoresSafeArea())
                .toolbar(.hidden, for: .navigationBar)
            }
        }
        .preferredColorScheme(usesDarkMode ? .dark : .light)
        .tint(Color("AccentColor"))
        .onChange(of: scenePhase) { _, phase in
            if phase == .active && store.loadFailed { store.reload() }
        }
        .sheet(isPresented: $showingAdd) {
            NavigationStack {
                Form {
                    TextField("Habit name", text: $name)
                    if addFailed {
                        Text("Couldn’t save the habit. Try again.")
                    }
                }
                .navigationTitle("Add habit")
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") { showingAdd = false }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Pin habit") {
                            do {
                                try store.add(name)
                                showingAdd = false
                            } catch {
                                addFailed = true
                            }
                        }
                        .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                }
            }
        }
        .alert("Couldn’t update this habit", isPresented: $updateFailed) {
            Button("OK", role: .cancel) {}
        }
    }

    private var themeButton: some View {
        Button {
            usesDarkMode.toggle()
        } label: {
            Image(systemName: usesDarkMode ? "sun.max" : "moon")
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .background(.background, in: Circle())
        .accessibilityLabel(usesDarkMode ? "Switch to light mode" : "Switch to dark mode")
        .accessibilityValue(colorScheme == .dark ? "Dark mode" : "Light mode")
        .accessibilityIdentifier("theme-toggle")
    }

    private func habitsSection(day: String) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Your habits")
                .font(.title2.weight(.semibold))
                .accessibilityAddTraits(.isHeader)
            if store.habits.isEmpty {
                Text("Pin a habit you’d like to make time for today.")
                    .foregroundStyle(.secondary)
            }
            ForEach(store.habits) { habit in
                let done = habit.completions.contains(day)
                ViewThatFits(in: .horizontal) {
                    HStack {
                        habitTitle(habit, done: done).fixedSize(horizontal: true, vertical: false)
                        Spacer(minLength: 12)
                        habitAction(habit, done: done, day: day)
                    }
                    VStack(alignment: .leading) {
                        habitTitle(habit, done: done)
                        habitAction(habit, done: done, day: day)
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 6)
                .background(.background, in: RoundedRectangle(cornerRadius: 16))
            }
            Button {
                name = ""
                addFailed = false
                showingAdd = true
            } label: {
                Label("Add habit", systemImage: "plus")
                    .frame(minHeight: 44)
            }
            .buttonStyle(.bordered)
        }
    }

    private func habitTitle(_ habit: Habit, done: Bool) -> some View {
        Label(habit.name, systemImage: done ? "sparkle" : "circle")
            .accessibilityValue(done ? "Done" : "Ready to log")
    }

    private func habitAction(_ habit: Habit, done: Bool, day: String) -> some View {
        Button {
            do {
                try store.setCompleted(!done, for: habit.id, day: day)
            } catch {
                updateFailed = true
            }
        } label: {
            Text(done ? "Undo" : "Log")
                .frame(minWidth: 44, minHeight: 44)
        }
        .buttonStyle(.borderless)
        .accessibilityLabel(done ? "Undo \(habit.name)" : "Log \(habit.name)")
    }
}
