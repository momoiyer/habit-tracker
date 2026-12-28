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

    func testStarterGoalsUpdateProteinShakeAndDoNotReseedRemovedShower() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let shake = try XCTUnwrap(Habit.seeds.first { $0.name == "Protein shake" })
        let shower = try XCTUnwrap(Habit.seeds.first { $0.name == "Shower" })
        let store = GoalStore(directory: directory)
        let date = Date()
        let original = Goal(source: shake.goalSource, period: .weekly, target: 2,
                            startDate: date, unit: .servings)
        let monthly = Goal(source: shake.goalSource, period: .monthly, target: 10,
                           startDate: date, unit: .servings)
        try store.save(original)
        try store.save(monthly)
        try store.addEntry(goal: original, amount: 1, date: date)
        try store.applyStarterGoals(activities: Habit.seeds, on: date)

        let dailyShake = try XCTUnwrap(store.goals.first { $0.id == original.id })
        XCTAssertEqual(dailyShake.period, .daily)
        XCTAssertEqual(dailyShake.target, 2)
        XCTAssertEqual(dailyShake.startDate, original.startDate)
        XCTAssertEqual(store.goals.first { $0.id == monthly.id }, monthly)
        XCTAssertEqual(store.entries.first?.goalID, original.id)

        let example = try XCTUnwrap(store.goals.first { $0.source == shower.goalSource })
        XCTAssertEqual(example.period, .daily)
        XCTAssertEqual(example.target, 1)
        try store.remove(example.id)
        var edited = dailyShake
        edited.period = .weekly
        try store.save(edited)

        let reopened = GoalStore(directory: directory)
        try reopened.applyStarterGoals(activities: Habit.seeds, on: date)
        XCTAssertEqual(reopened.goals, [edited, monthly])
    }

    func testCalendarDeduplicatesAnActivityWithoutMergingDifferentActivitiesWithSameIcon() {
        let walk = CalendarActivityMark(kind: .source(.workout(.outdoorWalk)),
                                        icon: "figure.walk", name: "Outdoor walk")
        let other = CalendarActivityMark(kind: .source(.habit(UUID())), icon: walk.icon, name: "Stretch")
        let unique = CalendarActivityMark.unique([walk, walk, other, walk])
        XCTAssertEqual(unique.map(\.name), ["Outdoor walk", "Stretch"])
    }

    func testCyclingEnvironmentIsClassifiedOnlyWhenRecorded() {
        func cycling(_ indoors: Bool?) -> HealthWorkout {
            let start = day(4, hour: 9)
            return HealthWorkout(id: UUID(), activity: .cycling, start: start,
                                 end: start + 900, duration: 900, indoors: indoors, source: "Fixture")
        }
        XCTAssertEqual(cycling(true).catalogSource, .workout(.indoorCycling))
        XCTAssertEqual(cycling(false).catalogSource, .workout(.outdoorCycling))
        XCTAssertEqual(cycling(nil).catalogSource, .workout(.cycling))
        XCTAssertFalse(WorkoutGoalKind.outdoorCycling.matches(cycling(true)))
        XCTAssertFalse(WorkoutGoalKind.outdoorCycling.matches(cycling(nil)))
    }

    func testInitialGoalsUsePastDataWhileGoalsCreatedAfterSetupStayProspective() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = GoalStore(directory: directory)
        let original = Goal(source: .steps, period: .daily, target: 8_000, startDate: day(10),
                            startTimeZone: calendar.timeZone, unit: .steps)
        try store.save(original)
        try store.applyInitialHistory(activities: Habit.seeds, on: day(10))

        let updated = try XCTUnwrap(store.goals.first { $0.id == original.id })
        let oldDay = day(5, hour: 12)
        let data = GoalProgressData(steps: [day(5): 3_500])
        XCTAssertEqual(updated.target, 8_000)
        XCTAssertEqual(updated.startDate, original.startDate)
        XCTAssertEqual(data.amount(for: updated, habits: [], entries: [], on: oldDay, calendar: calendar), 3_500)
        XCTAssertEqual(store.goals.filter { $0.source == .steps }.count, 1)
        let sleep = try XCTUnwrap(store.goals.first { $0.source == .sleep })
        XCTAssertNil(GoalProgressData().amount(for: sleep, habits: [], entries: [], on: oldDay, calendar: calendar))
        XCTAssertTrue(store.entries.isEmpty)

        try store.remove(sleep.id)
        let later = Goal(source: .sleep, period: .daily, target: 450, startDate: day(12),
                         startTimeZone: calendar.timeZone, unit: .minutes)
        try store.save(later)
        let reopened = GoalStore(directory: directory)
        try reopened.applyInitialHistory(activities: Habit.seeds, on: day(13))
        XCTAssertEqual(reopened.goals.filter { $0.source == .sleep }, [later])
        XCTAssertNil(reopened.goals.first { $0.id == later.id }?.habitWindow(on: oldDay, calendar: calendar))
    }

    func testAnInitialWorkoutGoalCanUseWorkoutsBeforeItsCreation() {
        let start = day(4, hour: 9)
        let workout = HealthWorkout(id: UUID(), activity: .yoga, start: start,
                                    end: start + 1_800, duration: 1_800, indoors: true, source: "Fixture")
        let goal = Goal(source: .workout(.yoga), period: .daily, target: 30, startDate: day(10),
                        startTimeZone: calendar.timeZone, unit: .minutes, includesPastDates: true)
        XCTAssertEqual(goal.workoutCount([workout], on: day(4, hour: 12), calendar: calendar), 30)
    }

    func testChecklistOverridesALegacyEntryWithoutRemovingItsQuantity() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = HabitStore(directory: directory)
        let shake = try XCTUnwrap(store.allActivities.first { $0.name == "Protein shake" })
        let date = Calendar.current.startOfDay(for: .now)
        let goal = Goal(source: shake.goalSource, period: .daily, target: 2, startDate: date, unit: .servings)
        let entry = GoalEntry(goal: goal, date: date, amount: 2, timeZone: .current)
        XCTAssertTrue(shake.isChecklist)
        XCTAssertTrue(shake.isChecked(on: date, entries: [entry]))

        try store.setChecked(false, for: shake.id, on: date)
        let unchecked = try XCTUnwrap(HabitStore(directory: directory).allActivities.first { $0.id == shake.id })
        XCTAssertFalse(unchecked.isChecked(on: date, entries: [entry]))
        XCTAssertEqual(entry.amount, 2)

        try store.setChecked(true, for: shake.id, on: date)
        let checked = try XCTUnwrap(HabitStore(directory: directory).allActivities.first { $0.id == shake.id })
        XCTAssertTrue(checked.isChecked(on: date, entries: []))
        let previous = try XCTUnwrap(Calendar.current.date(byAdding: .day, value: -1, to: date))
        XCTAssertFalse(checked.isChecked(on: previous, entries: []))
    }

    func testUpdatingMeasuredEntryKeepsItsIdentityAndDate() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = GoalStore(directory: directory)
        let date = Date()
        let goal = Goal(source: .workout(.yoga), period: .daily, target: 30, startDate: date, unit: .minutes)
        try store.save(goal)
        try store.addEntry(goal: goal, amount: 15, date: date)
        let original = try XCTUnwrap(store.entries.first)
        try store.updateEntry(original.id, amount: 20)
        let reloaded = GoalStore(directory: directory)
        XCTAssertEqual(reloaded.entries.count, 1)
        let updated = try XCTUnwrap(reloaded.entries.first)
        XCTAssertEqual(updated.id, original.id)
        XCTAssertEqual(updated.date, original.date)
        XCTAssertEqual(updated.goalID, goal.id)
        XCTAssertEqual(updated.amount, 20)
    }

    func testNightBrushingConsolidatesLegacyNameAndKeepsTheOldEntry() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = HabitStore(directory: directory)
        try store.add("Brush teeth", checklist: true)
        let legacy = try XCTUnwrap(store.allActivities.first { $0.name == "Brush teeth" })
        let night = try XCTUnwrap(Habit.visibleCatalog(store.allActivities).first { $0.name == "Brush teeth at night" })
        XCTAssertEqual(Habit.visibleCatalog(store.allActivities).filter(\.isNightBrushing).count, 1)
        XCTAssertEqual(night.icon, "tooth")
        let date = Calendar.current.startOfDay(for: .now)
        let oldGoal = Goal(source: legacy.goalSource, period: .daily, target: 1, startDate: date)
        let entry = GoalEntry(goal: oldGoal, date: date, amount: 1, timeZone: .current)
        XCTAssertTrue(night.isChecked(on: date, entries: [entry], variants: store.allActivities))

        try store.setChecked(false, for: night.id, on: date)
        let reloaded = HabitStore(directory: directory)
        let current = try XCTUnwrap(reloaded.allActivities.first { $0.id == night.id })
        XCTAssertFalse(current.isChecked(on: date, entries: [entry], variants: reloaded.allActivities))
        XCTAssertEqual(entry.goal.source, legacy.goalSource)
    }
}

extension GoalTests {
    func testLifeEntriesShareGoalProgressAndPreserveEarlierDates() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = HabitStore(directory: directory)
        let reading = try XCTUnwrap(store.allActivities.first { $0.name == "Reading" })
        let date = Calendar.current.date(from: DateComponents(year: 2024, month: 2, day: 14, hour: 12))!
        let yesterday = calendar.date(byAdding: .day, value: -1, to: date)!
        try store.record(reading.id, on: yesterday, amount: 10)
        try store.record(reading.id, on: date, amount: reading.increment)
        try store.record(reading.id, on: date, amount: 20)
        try store.record(reading.id, on: date, amount: 30, replacing: 1)
        let saved = try XCTUnwrap(HabitStore(directory: directory).habits.first)
        let local = Calendar.current
        XCTAssertEqual(saved.amount(on: date), 45)
        XCTAssertEqual(saved.summary(.weekly, through: date).days, 2)
        XCTAssertEqual(saved.summary(.monthly, through: yesterday).amount, 10)
        for period in GoalPeriod.allCases {
            let goal = Goal(source: saved.goalSource, period: period, target: 60,
                            startDate: yesterday, unit: .minutes)
            XCTAssertEqual(GoalProgressData().amount(for: goal, habits: [saved], entries: [],
                                                     on: date, calendar: local), period == .daily ? 45 : 55)
        }
        try store.record(reading.id, on: date, amount: nil, replacing: 0)
        XCTAssertEqual(store.habits.first?.amount(on: date), 30)
        XCTAssertThrowsError(try store.record(reading.id, on: date, amount: 0))
        XCTAssertThrowsError(try store.record(reading.id, on: .distantFuture, amount: 1))
        XCTAssertThrowsError(try store.record(reading.id, on: date, amount: nil, replacing: 5))
    }

    func testPersonalLoggingSeparatesZeroFromMissingAndCountsRepeatedEvents() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = HabitStore(directory: directory)
        let date = Date.now
        let key = Habit.dayKey(for: date)
        let drink = try XCTUnwrap(store.allActivities.first { $0.name == "Alcohol" })
        XCTAssertFalse(drink.supportsGoal)
        XCTAssertNil(drink.entries?[key])
        try store.record(drink.id, on: date, amount: 0)
        XCTAssertEqual(HabitStore(directory: directory).habits.first?.entries?[key], [0])
        XCTAssertEqual(store.habits.first?.summary(.weekly, through: date).loggedDays, 1)
        XCTAssertEqual(store.habits.first?.summary(.weekly, through: date).days, 0)
        try store.record(drink.id, on: date, amount: drink.increment)
        try store.record(drink.id, on: date, amount: 1)
        XCTAssertEqual(store.habits.first?.entries?[key], [2, 1])
        XCTAssertEqual(store.habits.first?.summary(.weekly, through: date).days, 1)
        XCTAssertThrowsError(try store.record(drink.id, on: date, amount: 0))
        let sex = try XCTUnwrap(store.allActivities.first { $0.name == "Sex" })
        XCTAssertEqual(sex.amount(on: date), 0)
        for _ in 0..<2 { try store.record(sex.id, on: date, amount: sex.increment) }
        XCTAssertEqual(store.habits.first { $0.id == sex.id }?.amount(on: date), 2)
        let bath = try XCTUnwrap(store.allActivities.first { $0.name == "Bath" })
        let shower = try XCTUnwrap(store.allActivities.first { $0.name == "Shower" })
        try store.record(bath.id, on: date, amount: 1)
        XCTAssertFalse(store.allActivities.first { $0.id == shower.id }!.isChecked(on: date, entries: []))
        XCTAssertThrowsError(try store.record(shower.id, on: date, amount: 1))
    }
}
