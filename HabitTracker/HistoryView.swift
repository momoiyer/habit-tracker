import SwiftUI

struct HistoryView: View {
    let habits: [Habit]

    @AppStorage("hasRequestedAppleHealth") private var hasRequestedAccess = false
    @Environment(\.calendar) private var calendar
    @Environment(\.scenePhase) private var scenePhase
    @State private var month = Date.now
    @State private var selectedDate = Date.now
    @State private var reader = AppleHealthReader()
    @State private var workoutSnapshot: WorkoutSnapshot?

    private var visibleMonth: DateInterval? { calendar.dateInterval(of: .month, for: month) }
    private var canReadWorkouts: Bool {
        hasRequestedAccess && AppleHealthReader.isAvailable && scenePhase == .active
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    monthCalendar
                    selectedDay
                }
                .frame(maxWidth: 520, alignment: .leading)
                .padding()
                .frame(maxWidth: .infinity)
            }
            .background(Color("AccentColor").opacity(0.08).ignoresSafeArea())
            .navigationTitle("History")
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

    private var monthCalendar: some View {
        VStack(spacing: 10) {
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

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(minimum: 0), spacing: 0), count: 7), spacing: 4) {
                ForEach(weekdaySymbols.indices, id: \.self) { index in
                    Text(weekdaySymbols[index])
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .accessibilityHidden(true)
                }
                ForEach(monthDays.indices, id: \.self) { index in
                    if let date = monthDays[index] {
                        dayButton(date)
                    } else {
                        Color.clear.frame(height: 48).accessibilityHidden(true)
                    }
                }
            }
        }
        .padding(6)
        .background(.background, in: RoundedRectangle(cornerRadius: 16))
    }

    private var selectedDay: some View {
        let entries = habits.filter { $0.hasEntry(on: selectedDate) }
        let today = calendar.isDateInToday(selectedDate)

        return VStack(alignment: .leading, spacing: 12) {
            Text(selectedDate, format: .dateTime.weekday(.wide).month(.wide).day())
                .font(.title2.weight(.semibold))
                .accessibilityAddTraits(.isHeader)

            if entries.isEmpty {
                Text("No activities logged for this date.")
                    .foregroundStyle(.secondary)
            } else {
                ForEach(entries) { habit in
                    LabeledContent {
                        Text(habit.amount(on: selectedDate).formatted() + " " + habit.unit.shortLabel)
                    } label: {
                        Label(habit.name, systemImage: habit.icon)
                    }
                }
            }

            Divider()
            AppleHealthSection(date: selectedDate, isToday: today)
        }
    }

    private var weekdaySymbols: [String] {
        let symbols = calendar.veryShortStandaloneWeekdaySymbols
        let index = calendar.firstWeekday - 1
        return Array(symbols[index...] + symbols[..<index])
    }

    private var monthDays: [Date?] {
        guard let start = calendar.dateInterval(of: .month, for: month)?.start,
              let range = calendar.range(of: .day, in: .month, for: month) else { return [] }
        let leading = (calendar.component(.weekday, from: start) - calendar.firstWeekday + 7) % 7
        return Array(repeating: nil, count: leading) + range.map {
            calendar.date(byAdding: .day, value: $0 - range.lowerBound, to: start)
        }
    }

    private func dayButton(_ date: Date) -> some View {
        let entries = habits.filter { $0.hasEntry(on: date) }
        let workouts = workouts(on: date)
        let markCount = entries.count + workouts.count
        let selected = calendar.isDate(date, inSameDayAs: selectedDate)
        let future = calendar.compare(date, to: .now, toGranularity: .day) == .orderedDescending

        return Button {
            selectedDate = date
        } label: {
            VStack(spacing: 2) {
                Text(calendar.component(.day, from: date).formatted())
                    .fontWeight(selected ? .semibold : .regular)
                if let symbol = calendarSymbol(entries: entries, workouts: workouts) {
                    Image(systemName: symbol)
                        .font(.caption2)
                        .foregroundStyle(Color.accentColor)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 48)
            .background(Color.accentColor.opacity(selected ? 0.15 : 0), in: RoundedRectangle(cornerRadius: 10))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(future)
        .accessibilityLabel(date.formatted(date: .complete, time: .omitted))
        .accessibilityValue(markCount == 0 ? "No activities shown" : "\(markCount) activities")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func workouts(on date: Date) -> [HealthWorkout] {
        guard hasRequestedAccess, let workoutSnapshot, workoutSnapshot.month == visibleMonth else { return [] }
        return workoutSnapshot.byDay[date, default: []]
    }

    private func calendarSymbol(entries: [Habit], workouts: [HealthWorkout]) -> String? {
        if entries.count + workouts.count > 1 { return "circle.grid.2x2" }
        if let entry = entries.first { return entry.icon }
        guard let workout = workouts.first else { return nil }

        return switch workout.activity {
        case .walking: workout.indoors == true ? "figure.indoor.walk" : "figure.walk"
        case .yoga: "figure.yoga"
        case .running: "figure.run"
        case .cycling: "bicycle"
        case .hiking: "figure.hiking"
        case .swimming: "figure.pool.swim"
        default: "figure.cooldown"
        }
    }

    private struct MonthRead: Equatable {
        let month: DateInterval?
        let enabled: Bool
    }

    private struct WorkoutSnapshot {
        let month: DateInterval
        let byDay: [Date: [HealthWorkout]]
    }

    private func monthButton(_ title: String, symbol: String, offset: Int) -> some View {
        Button {
            guard let start = calendar.dateInterval(of: .month, for: month)?.start,
                  let destination = calendar.date(byAdding: .month, value: offset, to: start)
            else { return }
            month = destination
            selectedDate = calendar.isDate(destination, equalTo: .now, toGranularity: .month)
                ? calendar.startOfDay(for: .now)
                : destination
        } label: {
            Image(systemName: symbol)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
    }
}
