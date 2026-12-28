import XCTest

final class TodayTests: XCTestCase {
    @MainActor
    func testReadingWithoutGoalPersistsAndCanBeUndone() {
        let app = XCUIApplication()
        app.launchArguments = ["--test-store=HabitTrackerUITests-\(UUID().uuidString)"]

        func openReading() {
            app.launch()
            let log = app.buttons["life-log"]
            XCTAssertTrue(log.waitForExistence(timeout: 5))
            log.tap()
            let reading = app.buttons["Reading"]
            XCTAssertTrue(reading.waitForExistence(timeout: 5))
            reading.tap()
        }

        func assertMinutes(_ minutes: Int) {
            let total = app.staticTexts.matching(identifier: "life-total")
                .matching(NSPredicate(format: "label == %@", "\(minutes) min")).firstMatch
            XCTAssertTrue(total.waitForExistence(timeout: 5), "Expected \(minutes) min of reading")
        }

        openReading()
        assertMinutes(0)
        app.buttons["life-add"].tap()
        assertMinutes(15)

        app.terminate()
        openReading()
        assertMinutes(15)
        app.buttons["life-remove"].tap()
        assertMinutes(0)
    }

    @MainActor
    func testEditingActivityAndIconSurvivesRelaunch() {
        let app = XCUIApplication()
        app.launchArguments = ["--test-store=HabitTrackerUITests-\(UUID().uuidString)"]
        app.launch()
        app.buttons["tab-activities"].tap()
        let yoga = app.buttons["Edit Yoga"]
        XCTAssertTrue(yoga.waitForExistence(timeout: 5))
        yoga.tap()
        let name = app.textFields["activity-name"]
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        name.tap()
        name.typeText(" class")
        app.buttons["activity-icon-picker"].tap()
        app.buttons["activity-icon-figure.run"].tap()
        app.buttons["save-activity"].tap()
        XCTAssertTrue(app.buttons["Edit Yoga class"].waitForExistence(timeout: 5))
        app.terminate()
        app.launch()
        app.buttons["tab-activities"].tap()
        XCTAssertTrue(app.buttons["Edit Yoga class"].waitForExistence(timeout: 5))
    }

    @MainActor
    func testThemeDefaultsToLightAndPersistsAcrossLaunches() {
        let app = XCUIApplication()
        app.launchArguments = ["--test-store=HabitTrackerUITests-\(UUID().uuidString)"]
        app.launch()

        let toggle = app.buttons["theme-toggle"]
        XCTAssertTrue(toggle.waitForExistence(timeout: 5))
        XCTAssertEqual(toggle.label, "Switch to dark mode")
        XCTAssertEqual(toggle.value as? String, "Light mode")

        toggle.tap()
        XCTAssertEqual(toggle.label, "Switch to light mode")
        XCTAssertEqual(toggle.value as? String, "Dark mode")
        app.terminate()
        app.launch()
        XCTAssertTrue(toggle.waitForExistence(timeout: 5))
        XCTAssertEqual(toggle.label, "Switch to light mode")
        XCTAssertEqual(toggle.value as? String, "Dark mode")

        toggle.tap()
        XCTAssertEqual(toggle.label, "Switch to dark mode")
        XCTAssertEqual(toggle.value as? String, "Light mode")
        app.terminate()
        app.launch()
        XCTAssertTrue(toggle.waitForExistence(timeout: 5))
        XCTAssertEqual(toggle.label, "Switch to dark mode")
        XCTAssertEqual(toggle.value as? String, "Light mode")
    }

    @MainActor
    func testAppleHealthIsOptIn() {
        let app = XCUIApplication()
        app.launchArguments = ["--test-store=HabitTrackerUITests-\(UUID().uuidString)"]
        app.launch()

        XCTAssertFalse(app.buttons["Connect Apple Health"].exists)
        app.buttons["tab-settings"].tap()
        XCTAssertTrue(app.buttons["Connect Apple Health"].waitForExistence(timeout: 5))
    }

    @MainActor
    func testManualGoalCountsLogAndSurvivesRelaunch() {
        let app = XCUIApplication()
        app.launchArguments = ["--test-store=HabitTrackerUITests-\(UUID().uuidString)"]
        app.launch()
        XCTAssertFalse(app.buttons["Add habit"].exists)
        XCTAssertFalse(app.staticTexts["From Apple Health"].exists)
        app.buttons["tab-goals"].tap()
        let addGoal = app.buttons["Add goal"]
        XCTAssertTrue(addGoal.waitForExistence(timeout: 5))
        addGoal.tap()
        let saveGoal = app.buttons["Save goal"]
        XCTAssertTrue(saveGoal.waitForExistence(timeout: 5))
        saveGoal.tap()

        app.buttons["tab-daily"].tap()
        let yoga = app.buttons["log-goal-Yoga"]
        XCTAssertTrue(yoga.waitForExistence(timeout: 5))
        if !yoga.isHittable { app.scrollViews.firstMatch.swipeUp() }
        yoga.tap()
        let amount = app.textFields["manual-entry-amount"]
        XCTAssertTrue(amount.waitForExistence(timeout: 5))
        amount.tap()
        amount.typeText("15")
        app.buttons["save-goal-entry"].tap()

        XCTAssertTrue(yoga.waitForExistence(timeout: 5))
        XCTAssertTrue((yoga.value as? String)?.hasPrefix("15 of") == true)
        app.terminate()
        app.launch()
        XCTAssertTrue(yoga.waitForExistence(timeout: 5))
        XCTAssertTrue((yoga.value as? String)?.hasPrefix("15 of") == true)
        app.buttons["tab-history"].tap()
        app.buttons[Date().formatted(date: .complete, time: .omitted)].tap()
        XCTAssertTrue(app.staticTexts["Yoga"].waitForExistence(timeout: 5))
    }

    @MainActor
    func testActivitiesAndHistoryTabs() {
        let app = XCUIApplication()
        app.launchArguments = ["--test-store=HabitTrackerUITests-\(UUID().uuidString)"]
        app.launch()
        XCTAssertTrue(app.staticTexts["Today"].waitForExistence(timeout: 5))
        app.buttons["tab-activities"].tap()
        XCTAssertTrue(app.buttons["Edit Yoga"].waitForExistence(timeout: 5))
        app.buttons["tab-history"].tap()
        XCTAssertTrue(app.buttons["Previous month"].waitForExistence(timeout: 5))
        app.buttons["Previous month"].tap()
        XCTAssertTrue(app.buttons["Next month"].isEnabled)
        app.buttons["tab-daily"].tap()
        XCTAssertTrue(app.staticTexts["Today"].waitForExistence(timeout: 5))
    }

    @MainActor
    func testSharedThemeAndStarterShowerGoal() {
        let app = XCUIApplication()
        app.launchArguments = ["--test-store=HabitTrackerUITests-\(UUID().uuidString)"]
        app.launch()
        XCTAssertTrue(app.buttons["checklist-Shower"].waitForExistence(timeout: 5))
        let toggle = app.buttons["theme-toggle"]
        for tab in ["activities", "goals", "settings", "history", "daily"] {
            app.buttons["tab-\(tab)"].tap()
            XCTAssertTrue(toggle.waitForExistence(timeout: 5))
        }
        app.buttons["tab-history"].tap()
        toggle.tap()
        XCTAssertEqual(toggle.value as? String, "Dark mode")
        app.buttons["tab-daily"].tap()
        XCTAssertEqual(toggle.value as? String, "Dark mode")
    }

    @MainActor
    func testChecklistTogglesWithoutQuantityAndPersists() {
        let app = XCUIApplication()
        app.launchArguments = ["--test-store=HabitTrackerUITests-\(UUID().uuidString)"]
        app.launch()
        let routine = app.buttons["checklist-Morning supplement"]
        for _ in 0..<3 where !routine.isHittable { app.scrollViews.firstMatch.swipeUp() }
        XCTAssertEqual(routine.value as? String, "Not done")
        routine.tap()
        XCTAssertEqual(routine.value as? String, "Done")
        XCTAssertFalse(app.textFields["manual-entry-amount"].exists)

        app.terminate()
        app.launch()
        for _ in 0..<3 where !routine.isHittable { app.scrollViews.firstMatch.swipeUp() }
        XCTAssertEqual(routine.value as? String, "Done")
        routine.tap()
        XCTAssertEqual(routine.value as? String, "Not done")
    }

    @MainActor
    func testDailyDateNavigationAndTodayShortcut() {
        let app = XCUIApplication()
        app.launchArguments = ["--test-store=HabitTrackerUITests-\(UUID().uuidString)"]
        app.launch()
        XCTAssertTrue(app.staticTexts["Auto tracking"].waitForExistence(timeout: 5))
        let previous = app.buttons["daily-date-previous-week"]
        XCTAssertTrue(previous.waitForExistence(timeout: 5))
        previous.tap()
        let today = app.buttons["daily-date-today"]
        XCTAssertTrue(today.waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["daily-date-next-week"].isEnabled)
        today.tap()
        XCTAssertFalse(app.buttons["daily-date-next-week"].isEnabled)
        app.buttons["daily-date-calendar"].tap()
        XCTAssertTrue(app.navigationBars["Choose a date"].waitForExistence(timeout: 5))
        app.buttons["Done"].tap()
        XCTAssertTrue(previous.waitForExistence(timeout: 5))
    }
}

extension TodayTests {
    @MainActor
    func testPersonalDrinkLoggingAndExplicitZero() {
        let app = XCUIApplication()
        app.launchArguments = ["--test-store=HabitTrackerUITests-\(UUID().uuidString)"]
        app.launch()
        app.buttons["life-log"].tap()
        XCTAssertFalse(app.buttons["Alcohol"].exists)
        app.buttons["Personal"].tap()
        app.buttons["Alcohol"].tap()
        let total = app.staticTexts["life-total"]
        XCTAssertTrue(total.waitForExistence(timeout: 5))
        XCTAssertEqual(total.label, "Not logged")
        app.buttons["No alcohol this day"].tap()
        XCTAssertEqual(total.label, "0 standard drinks")
        app.buttons["life-add"].tap()
        XCTAssertEqual(total.label, "1 standard drink")
        app.buttons["life-remove"].tap()
        XCTAssertEqual(total.label, "Not logged")
    }
}
