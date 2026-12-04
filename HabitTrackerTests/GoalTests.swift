import Foundation
import HealthKit
import XCTest
@testable import HabitTracker

final class GoalTests: XCTestCase {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        calendar.firstWeekday = 2
        return calendar
    }

    private func day(_ decemberDay: Int, hour: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: decemberDay, hour: hour))!
    }

    func testManualGoalStartsMidWeekAndResetsAtNextWeek() throws {
        let legacy = """
        {"id":"A851BBAD-0911-4106-8DFF-8010CB635CAB","name":"Meditation","completions":[]}
        """
        var habit = try JSONDecoder().decode(Habit.self, from: Data(legacy.utf8))
        habit.completions = Set([7, 8, 9, 10, 14].map { Habit.dayKey(for: day($0), calendar: calendar) })
        let goal = Goal(source: .habit(habit.id), period: .weekly, target: 3, startDate: day(9, hour: 12))

        XCTAssertEqual(goal.habitCount(habit, on: day(8), calendar: calendar), 0)
        XCTAssertEqual(goal.habitCount(habit, on: day(9), calendar: calendar), 1)
        XCTAssertEqual(goal.habitCount(habit, on: day(13), calendar: calendar), 2)
        XCTAssertEqual(goal.habitCount(habit, on: day(14), calendar: calendar), 1)
    }

    func testWorkoutGoalFiltersDatesKindAndDuplicateIDs() {
        let goal = Goal(source: .workout(.outdoorWalk), period: .monthly, target: 4, startDate: day(2))
        func walk(_ start: Date, indoors: Bool?) -> HealthWorkout {
            HealthWorkout(id: UUID(), activity: .walking, start: start, end: start + 600,
                          duration: 600, indoors: indoors, source: "Test")
        }
        let eligible = walk(day(2), indoors: false)
        let nextMonth = day(32)
        let workouts = [
            walk(day(1), indoors: false), eligible, eligible, walk(day(3), indoors: true),
            walk(day(3), indoors: nil), walk(day(4, hour: 20), indoors: false),
            walk(nextMonth, indoors: false)
        ]

        XCTAssertEqual(goal.workoutCount(workouts, on: day(4, hour: 12), calendar: calendar), 1)
        XCTAssertEqual(goal.workoutCount(workouts, on: nextMonth, calendar: calendar), 1)
    }

    func testDailyGoalResetsAtMidnight() {
        var habit = Habit(name: "Supplements")
        habit.completions.insert(Habit.dayKey(for: day(4), calendar: calendar))
        let goal = Goal(source: .habit(habit.id), period: .daily, target: 1, startDate: day(4))

        XCTAssertEqual(goal.habitCount(habit, on: day(4, hour: 23), calendar: calendar), 1)
        XCTAssertEqual(goal.habitCount(habit, on: day(5), calendar: calendar), 0)
    }

    func testWorkoutCutoffDoesNotMoveWhenTimeZoneChanges() {
        var travelCalendar = calendar
        travelCalendar.timeZone = TimeZone(secondsFromGMT: 7 * 3600)!
        let goal = Goal(source: .workout(.anyWorkout), period: .monthly, target: 4,
                        startDate: day(3, hour: 1), startTimeZone: calendar.timeZone)

        XCTAssertEqual(goal.workoutWindow(on: day(4), calendar: travelCalendar)?.lowerBound, day(3))
    }

    func testGoalEntryMigrationPersistenceAndRemoval() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let date = Date()
        let goal = Goal(source: .workout(.outdoorWalk), period: .daily, target: 30,
                        startDate: date, unit: .minutes)
        try JSONEncoder().encode([goal]).write(to: directory.appendingPathComponent("goals.json"))
        let store = GoalStore(directory: directory)
        XCTAssertEqual(store.goals, [goal])
        try store.addEntry(goal: goal, amount: 10, date: date)
        try store.addEntry(goal: goal, amount: 5, date: date)

        let reloaded = GoalStore(directory: directory)
        let progress = GoalProgressData()
        XCTAssertEqual(progress.amount(for: goal, habits: [], entries: reloaded.entries, on: date), 15)
        try reloaded.removeEntry(try XCTUnwrap(reloaded.entries.first).id)
        XCTAssertEqual(progress.amount(for: goal, habits: [], entries: reloaded.entries, on: date), 5)
        try reloaded.remove(goal.id)
        XCTAssertEqual(GoalStore(directory: directory).entries.first?.goalID, goal.id)
    }

    func testDailyMetricEntryOverridesOnlyItsDayAndGoal() {
        let goal = Goal(source: .steps, period: .weekly, target: 50_000, startDate: day(7), unit: .steps)
        let separate = Goal(source: .steps, period: .weekly, target: 45_000, startDate: day(7), unit: .steps)
        let progress = GoalProgressData(steps: [day(7): 7_000, day(8): 8_000])
        let manual = GoalEntry(goal: goal, date: day(8), amount: 9_000)
        XCTAssertEqual(progress.amount(for: goal, habits: [], entries: [manual], on: day(8), calendar: calendar), 16_000)
        XCTAssertEqual(progress.amount(for: separate, habits: [], entries: [manual], on: day(8), calendar: calendar), 15_000)
    }

    func testSleepGoalUsesWholeMinutes() {
        let goal = Goal(source: .sleep, period: .daily, target: 480, startDate: day(4), unit: .minutes)
        let progress = GoalProgressData(sleep: [day(4): 419 * 60 + 40])
        XCTAssertEqual(progress.amount(for: goal, habits: [], entries: [], on: day(4), calendar: calendar), 419)
    }

    func testWorkoutMinutesUseDurationsAndDeduplicate() {
        let start = day(4, hour: 9)
        let workout = HealthWorkout(id: UUID(), activity: .yoga, start: start,
                                    end: start + 900, duration: 900, indoors: true, source: "Fixture")
        let goal = Goal(source: .workout(.yoga), period: .daily, target: 30,
                        startDate: day(4), unit: .minutes)
        XCTAssertEqual(goal.workoutCount([workout, workout], on: day(4, hour: 12), calendar: calendar), 15)
    }

    func testManualEntryStaysOnItsRecordedCalendarDayAfterTravel() {
        var travel = calendar
        travel.timeZone = TimeZone(secondsFromGMT: -8 * 3600)!
        let goal = Goal(source: .sleep, period: .daily, target: 480, startDate: day(4),
                        startTimeZone: calendar.timeZone, unit: .minutes)
        let entry = GoalEntry(goal: goal, date: day(4), amount: 420, timeZone: calendar.timeZone)
        let localNoon = travel.date(from: DateComponents(year: 2026, month: 12, day: 4, hour: 12))!
        XCTAssertEqual(entry.day(in: travel), travel.startOfDay(for: localNoon))
        XCTAssertEqual(GoalProgressData().amount(for: goal, habits: [], entries: [entry],
                                                on: localNoon, calendar: travel), 420)
    }
}
