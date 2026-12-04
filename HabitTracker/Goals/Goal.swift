import Foundation

enum GoalPeriod: String, Codable, CaseIterable, Identifiable {
    case daily, weekly, monthly

    var id: Self { self }
    var title: String { rawValue.capitalized }

    var component: Calendar.Component {
        switch self {
        case .daily: .day
        case .weekly: .weekOfYear
        case .monthly: .month
        }
    }
}

enum WorkoutGoalKind: String, Codable, CaseIterable, Identifiable {
    case anyWorkout, yoga, walk, outdoorWalk, indoorWalk

    var id: Self { self }

    var title: String {
        switch self {
        case .anyWorkout: "Any workout"
        case .yoga: "Yoga"
        case .walk: "Walk"
        case .outdoorWalk: "Outdoor walk"
        case .indoorWalk: "Indoor walk"
        }
    }

    func matches(_ workout: HealthWorkout) -> Bool {
        switch self {
        case .anyWorkout: true
        case .yoga: workout.activity == .yoga
        case .walk: workout.activity == .walking
        case .outdoorWalk: workout.activity == .walking && workout.indoors == false
        case .indoorWalk: workout.activity == .walking && workout.indoors == true
        }
    }
}

enum GoalSource: Codable, Hashable {
    case habit(UUID)
    case workout(WorkoutGoalKind)
    case steps
    case sleep
}

struct Goal: Codable, Identifiable, Hashable {
    var id = UUID()
    let source: GoalSource
    var period: GoalPeriod
    var target: Int
    let startDate: Date
    var startTimeZone: TimeZone?
    var unit: ActivityUnit?

    var measure: ActivityUnit { unit ?? .count }
    var countsCompletedDays: Bool {
        if case .habit = source { return unit == nil }
        return false
    }

    func title(in habits: [Habit]) -> String {
        if let activity = habits.first(where: { $0.goalSource == source }) { return activity.name }
        switch source {
        case .habit: return "Activity"
        case .workout(let kind): return kind.title
        case .steps: return "Steps"
        case .sleep: return "Sleep"
        }
    }

    func icon(in habits: [Habit]) -> String {
        if let activity = habits.first(where: { $0.goalSource == source }) { return activity.icon }
        switch source {
        case .habit: return "sparkle"
        case .workout: return "figure.cooldown"
        case .steps: return "shoeprints.fill"
        case .sleep: return "moon.zzz"
        }
    }

    func isActive(on day: Date) -> Bool {
        habitWindow(on: day) != nil
    }

    var usesDailyTotal: Bool { source == .steps || source == .sleep || countsCompletedDays }

    var measureLabel: String { countsCompletedDays ? "days" : measure.shortLabel }

    private func window(on date: Date, calendar: Calendar, cutoff: Date) -> Range<Date>? {
        guard let period = calendar.dateInterval(of: period.component, for: date) else { return nil }
        let start = max(period.start, cutoff)
        return start < period.end && start <= date ? start..<period.end : nil
    }

    func workoutWindow(on date: Date, calendar: Calendar = .current) -> Range<Date>? {
        var creationCalendar = calendar
        creationCalendar.timeZone = startTimeZone ?? calendar.timeZone
        return window(on: date, calendar: calendar, cutoff: creationCalendar.startOfDay(for: startDate))
    }

    func habitWindow(on date: Date, calendar: Calendar = .current) -> Range<Date>? {
        var creationCalendar = calendar
        creationCalendar.timeZone = startTimeZone ?? calendar.timeZone
        let components = creationCalendar.dateComponents([.era, .year, .month, .day], from: startDate)
        guard let cutoff = calendar.date(from: components) else { return nil }
        return window(on: date, calendar: calendar, cutoff: cutoff)
    }

    func habitCount(_ habit: Habit, on date: Date, calendar: Calendar = .current) -> Int {
        guard source == .habit(habit.id), let window = habitWindow(on: date, calendar: calendar) else {
            return 0
        }

        var day = window.lowerBound
        var count = 0
        let today = calendar.startOfDay(for: date)
        while day <= today {
            let amount = habit.amount(on: day, calendar: calendar)
            count += countsCompletedDays ? (amount > 0 ? 1 : 0) : amount
            guard let next = calendar.date(byAdding: .day, value: 1, to: day) else { break }
            day = next
        }
        return count
    }

    func habitProgress(_ habit: Habit, on date: Date, calendar: Calendar = .current) -> Int {
        habitCount(habit, on: date, calendar: calendar)
    }

    func workoutCount(_ workouts: [HealthWorkout], on date: Date, calendar: Calendar = .current) -> Int {
        guard case let .workout(kind) = source, let window = workoutWindow(on: date, calendar: calendar) else {
            return 0
        }
        var seen = Set<UUID>()
        let matches = workouts.filter {
            window.contains($0.start) && $0.start <= date && kind.matches($0) && seen.insert($0.id).inserted
        }
        if measure == .minutes {
            return Int(matches.reduce(0) { $0 + $1.duration } / 60)
        }
        return matches.count
    }
}
