import SwiftUI

struct HistoryView: View {
    let habits: [Habit]
    let goals: [Goal]
    let entries: [GoalEntry]

    @AppStorage("hasRequestedAppleHealth") private var hasRequestedAccess = false
    @Environment(\.calendar) private var calendar
    @Environment(\.scenePhase) private var scenePhase
    @State private var month = Date.now
    @State private var selectedDay: DaySelection?
    @State private var reader = AppleHealthReader()
    @State private var workoutSnapshot: WorkoutSnapshot?

    private var visibleMonth: DateInterval? { calendar.dateInterval(of: .month, for: month) }
    private var canReadWorkouts: Bool {
        hasRequestedAccess && AppleHealthReader.isAvailable && scenePhase == .active
    }

    var body: some View {
        NavigationStack {
            GeometryReader { geometry in
                ScrollView {
                    monthCalendar(height: geometry.size.height - 24)
                        .frame(maxWidth: 660)
                        .padding(12)
                        .frame(maxWidth: .infinity)
                }
            }
            .background(Color("AccentColor").opacity(0.08).ignoresSafeArea())
            .navigationTitle("History")
            .navigationBarTitleDisplayMode(.inline)
        }
        .sheet(item: $selectedDay) { day in
            ActivityDaySheet(date: day.date, activities: loggedActivities(on: day.date),
                             workouts: workouts(on: day.date), iconForWorkout: icon(for:), reader: reader,
                             loadingWorkouts: canReadWorkouts && workoutSnapshot?.month != visibleMonth)
        }
        .task(id: MonthRead(month: visibleMonth, enabled: canReadWorkouts)) {
            guard canReadWorkouts, let month = visibleMonth,
                  let tomorrow = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: .now))
            else { return }

            let workouts = try? await reader.readWorkouts(from: month.start, to: min(month.end, tomorrow))
            guard !Task.isCancelled else { return }
            workoutSnapshot = WorkoutSnapshot(
                month: month,
                byDay: Dictionary(grouping: workouts ?? []) { calendar.startOfDay(for: $0.start) }
            )
        }
    }

    private func monthCalendar(height: CGFloat) -> some View {
        let days = monthDays
        let weeks = max(1, (days.count + 6) / 7)
        let dayHeight = max(50, (height - 100) / CGFloat(weeks))

        return VStack(spacing: 8) {
            HStack {
                monthButton("Previous month", symbol: "chevron.left", offset: -1)
                Spacer()
                Text(month, format: .dateTime.month(.wide).year())
                    .font(.headline)
                    .multilineTextAlignment(.center)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                monthButton("Next month", symbol: "chevron.right", offset: 1)
                    .disabled(calendar.isDate(month, equalTo: .now, toGranularity: .month))
            }

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(minimum: 0), spacing: 1, alignment: .top), count: 7),
                      alignment: .center, spacing: 1) {
                ForEach(weekdaySymbols.indices, id: \.self) { index in
                    Text(weekdaySymbols[index])
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .accessibilityHidden(true)
                }
                ForEach(days.indices, id: \.self) { index in
                    if let date = days[index] {
                        dayButton(date, height: dayHeight)
                    } else {
                        Color.clear.frame(height: dayHeight).accessibilityHidden(true)
                    }
                }
            }
        }
        .padding(5)
        .background(.background, in: RoundedRectangle(cornerRadius: 18))
    }

    private var weekdaySymbols: [String] {
        let symbols = calendar.veryShortStandaloneWeekdaySymbols
        let index = calendar.firstWeekday - 1
        return Array(symbols[index...] + symbols[..<index])
    }

    private var monthDays: [Date?] {
        guard let start = visibleMonth?.start,
              let range = calendar.range(of: .day, in: .month, for: month) else { return [] }
        let leading = (calendar.component(.weekday, from: start) - calendar.firstWeekday + 7) % 7
        return Array(repeating: nil, count: leading) + range.map {
            calendar.date(byAdding: .day, value: $0 - range.lowerBound, to: start)
        }
    }

    private func dayButton(_ date: Date, height: CGFloat) -> some View {
        let activities = loggedActivities(on: date).filter { !$0.archivedMeasurement && !$0.personal }
        let dayWorkouts = workouts(on: date)
        let marks = CalendarActivityMark.unique(
            activities.map { CalendarActivityMark(kind: .source($0.source), icon: $0.icon, name: $0.name) }
            + dayWorkouts.map { workout in
                CalendarActivityMark(
                    kind: workout.catalogSource.map(CalendarActivityMark.Kind.source) ?? .workoutType(workout.activity.rawValue),
                    icon: icon(for: workout), name: workout.title
                )
            }
        )
        let activityNames = marks.map(\.name)
        let isToday = calendar.isDateInToday(date)
        let future = calendar.compare(date, to: .now, toGranularity: .day) == .orderedDescending

        return Button {
            selectedDay = DaySelection(date: date)
        } label: {
            VStack(spacing: 5) {
                Text(calendar.component(.day, from: date).formatted())
                    .font(.caption.weight(isToday ? .bold : .medium))
                    .foregroundStyle(isToday ? Color.accentColor : .primary)
                if !marks.isEmpty {
                    LazyVGrid(columns: Array(repeating: GridItem(.fixed(10), spacing: 2), count: min(marks.count, 3)),
                              alignment: .center, spacing: 3) {
                        ForEach(marks.indices, id: \.self) { index in
                            ActivityIcon(symbol: marks[index].icon, size: 10)
                                .font(.system(size: 9, weight: .medium))
                                .frame(width: 10, height: 11)
                        }
                    }
                    .foregroundStyle(Color.accentColor)
                    .accessibilityHidden(true)
                }
            }
            .padding(.vertical, 6)
            .frame(maxWidth: .infinity, minHeight: height, alignment: .top)
            .background(Color.accentColor.opacity(isToday ? 0.12 : 0.025), in: RoundedRectangle(cornerRadius: 8))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .opacity(future ? 0.45 : 1)
        .disabled(future)
        .accessibilityLabel(date.formatted(date: .complete, time: .omitted))
        .accessibilityValue(activityNames.isEmpty ? "No activities shown" : activityNames.formatted(.list(type: .and)))
        .accessibilityHint("Shows activity details")
    }

    private func loggedActivities(on date: Date) -> [LoggedActivity] {
        let dayEntries = entries.filter { calendar.isDate(date, inSameDayAs: $0.day(in: calendar)) }
        let checkmarks = Habit.visibleCatalog(habits).compactMap { habit -> LoggedActivity? in
            let checked = habit.isChecklist
                ? habit.isChecked(on: date, entries: dayEntries, calendar: calendar, variants: habits)
                : habit.hasRecordedCheckmark(on: date, calendar: calendar)
            guard checked else { return nil }
            return LoggedActivity(id: .checkmark(habit.id), source: habit.goalSource, name: habit.name,
                                  icon: habit.icon, amount: nil, unit: "")
        }
        let oldLogs = habits.compactMap { habit -> LoggedActivity? in
            guard habit.unit != .steps, habit.hasEntry(on: date) ||
                habit.entries?[Habit.dayKey(for: date)] == [0] else { return nil }
            return LoggedActivity(id: .legacy(habit.id), source: habit.goalSource, name: habit.name, icon: habit.icon,
                                  amount: habit.amount(on: date), unit: habit.unit.shortLabel,
                                  archivedMeasurement: habit.isChecklist || habit.isNightBrushing,
                                  personal: habit.category == .personal,
                                  quantity: habit.isLifeLog ? habit.quantity(habit.amount(on: date)) : nil)
        }
        let newLogs = dayEntries.compactMap { entry -> LoggedActivity? in
            let goal = goals.first { $0.id == entry.goalID } ?? entry.goal
            switch goal.source {
            case .steps, .sleep: return nil
            default:
                let checklist = habits.contains { $0.goalSource == goal.source && ($0.isChecklist || $0.isNightBrushing) }
                return LoggedActivity(id: .entry(entry.id), source: goal.source, name: goal.title(in: habits),
                                      icon: goal.icon(in: habits), amount: entry.amount,
                                      unit: entry.goal.measureLabel(for: entry.amount),
                                      archivedMeasurement: checklist)
            }
        }
        return checkmarks + oldLogs + newLogs
    }

    private func icon(for workout: HealthWorkout) -> String {
        guard let source = workout.catalogSource else { return workout.icon }
        return habits.first { $0.healthSource == source }?.icon ?? workout.icon
    }

    private func workouts(on date: Date) -> [HealthWorkout] {
        guard hasRequestedAccess, let workoutSnapshot, workoutSnapshot.month == visibleMonth else { return [] }
        return workoutSnapshot.byDay[calendar.startOfDay(for: date), default: []]
    }

    private func monthButton(_ title: String, symbol: String, offset: Int) -> some View {
        Button {
            guard let start = visibleMonth?.start,
                  let destination = calendar.date(byAdding: .month, value: offset, to: start)
            else { return }
            month = destination
        } label: {
            Image(systemName: symbol)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
    }

    private struct DaySelection: Identifiable {
        let date: Date
        var id: Date { date }
    }

    private struct MonthRead: Equatable {
        let month: DateInterval?
        let enabled: Bool
    }

    private struct WorkoutSnapshot {
        let month: DateInterval
        let byDay: [Date: [HealthWorkout]]
    }
}

struct CalendarActivityMark {
    enum Kind: Hashable {
        case source(GoalSource)
        case workoutType(UInt)
    }

    let kind: Kind
    let icon: String
    let name: String

    static func unique(_ marks: [Self]) -> [Self] {
        var seen = Set<Kind>()
        return marks.filter { seen.insert($0.kind).inserted }
    }
}

private struct LoggedActivity: Identifiable {
    enum ID: Hashable {
        case checkmark(UUID)
        case legacy(UUID)
        case entry(UUID)
    }

    let id: ID
    let source: GoalSource
    let name: String
    let icon: String
    let amount: Int?
    let unit: String
    var archivedMeasurement = false
    var personal = false
    var quantity: String?
}

private struct ActivityDaySheet: View {
    let date: Date
    let activities: [LoggedActivity]
    let workouts: [HealthWorkout]
    let iconForWorkout: (HealthWorkout) -> String
    let reader: AppleHealthReader
    let loadingWorkouts: Bool

    @Environment(\.dismiss) private var dismiss
    @State private var walkSteps: [UUID: Int] = [:]

    var body: some View {
        NavigationStack {
            List {
                if loadingWorkouts {
                    ProgressView("Reading workouts")
                } else if activities.isEmpty && workouts.isEmpty {
                    Text("No activities available for this date.")
                        .foregroundStyle(.secondary)
                }
                let personal = activities.filter(\.personal)
                if !personal.isEmpty {
                    DisclosureGroup("Personal") {
                        ForEach(personal) { activity in activityRow(activity) }
                    }
                }
                ForEach(activities.filter { !$0.archivedMeasurement && !$0.personal }) { activity in
                    activityRow(activity)
                }
                ForEach(workouts) { workout in
                    Label {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(workout.title)
                            Text(Duration.seconds(workout.duration).formatted(.units(allowed: [.hours, .minutes], width: .narrow)))
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                            if let steps = walkSteps[workout.id] {
                                Label("\(steps.formatted()) steps", systemImage: "shoeprints.fill")
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    } icon: {
                        Image(systemName: iconForWorkout(workout))
                    }
                }
                let archive = activities.filter(\.archivedMeasurement)
                if !archive.isEmpty {
                    Section("Earlier measured entries") {
                        ForEach(archive) { activity in
                            activityRow(activity)
                        }
                    }
                }
            }
            .navigationTitle(date.formatted(.dateTime.month(.wide).day()))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .task(id: workouts.map(\.id)) {
            for workout in workouts where workout.activity == .walking {
                guard !Task.isCancelled else { return }
                if let steps = try? await reader.readWorkoutSteps(workout.id), !Task.isCancelled {
                    walkSteps[workout.id] = steps
                }
            }
        }
    }
    private func activityRow(_ activity: LoggedActivity) -> some View {
        Label {
            VStack(alignment: .leading, spacing: 4) {
                Text(activity.name)
                Text(activity.quantity ?? activity.amount.map { "\($0.formatted()) \(activity.unit)" } ?? "Done")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        } icon: {
            ActivityIcon(symbol: activity.icon)
        }
    }

}
