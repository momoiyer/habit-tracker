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

    func testSuggestedManualMinutesAccumulateAndUndoSurvivesReload() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = HabitStore(directory: directory)
        let activity = try XCTUnwrap(store.allActivities.first { $0.name == "Meditation" })
        let date = day(4, hour: 12)
        let key = Habit.dayKey(for: date, calendar: calendar)
        let goal = Goal(source: .habit(activity.id), period: .daily, target: 20,
                        startDate: day(4), unit: .minutes)

        try store.logIncrement(for: activity.id, day: key)
        try store.logIncrement(for: activity.id, day: key)
        XCTAssertEqual(goal.habitProgress(try XCTUnwrap(store.habits.first), on: date, calendar: calendar), 20)
        try store.undoIncrement(for: activity.id, day: key)

        let reloaded = HabitStore(directory: directory)
        XCTAssertEqual(goal.habitProgress(try XCTUnwrap(reloaded.habits.first), on: date, calendar: calendar), 10)
    }

    func testWorkoutMinutesUseDurationsAndDeduplicate() {
        let start = day(4, hour: 9)
        let workout = HealthWorkout(id: UUID(), activity: .yoga, start: start,
                                    end: start + 900, duration: 900, indoors: true, source: "Fixture")
        let goal = Goal(source: .workout(.yoga), period: .daily, target: 30,
                        startDate: day(4), unit: .minutes)
        XCTAssertEqual(goal.workoutCount([workout, workout], on: day(4, hour: 12), calendar: calendar), 15)
    }
}
