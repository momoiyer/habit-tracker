import XCTest

final class TodayTests: XCTestCase {
    @MainActor
    func testPinLogUndoAndPersistHabit() {
        let app = XCUIApplication()
        app.launchArguments = ["--test-store=HabitTrackerUITests-\(UUID().uuidString)"]
        app.launch()
        app.buttons["Add habit"].tap()
        let name = app.textFields["Habit name"]
        name.tap()
        name.typeText("Meditation")
        app.buttons["Pin habit"].tap()

        let log = app.buttons["Log Meditation"]
        let undo = app.buttons["Undo Meditation"]
        XCTAssertTrue(log.waitForExistence(timeout: 5))
        log.tap()
        XCTAssertTrue(undo.waitForExistence(timeout: 5))
        app.terminate()
        app.launch()
        XCTAssertTrue(undo.waitForExistence(timeout: 5))
        undo.tap()
        XCTAssertTrue(log.waitForExistence(timeout: 5))
        app.terminate()
        app.launch()
        XCTAssertTrue(log.waitForExistence(timeout: 5))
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

        XCTAssertTrue(app.staticTexts["From Apple Health"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Connect Apple Health"].exists)
        XCTAssertFalse(app.datePickers["Health history"].exists)
    }

    @MainActor
    func testManualGoalCountsLogAndSurvivesRelaunch() {
        let app = XCUIApplication()
        app.launchArguments = ["--test-store=HabitTrackerUITests-\(UUID().uuidString)"]
        app.launch()
        app.buttons["Add habit"].tap()
        let name = app.textFields["Habit name"]
        name.tap()
        name.typeText("Meditation")
        app.buttons["Pin habit"].tap()

        app.buttons["Add goal"].tap()
        app.buttons["Save goal"].tap()
        let progress = app.staticTexts["goal-progress"]
        XCTAssertTrue(progress.waitForExistence(timeout: 5))
        XCTAssertEqual(progress.label, "0 of 1 · Weekly")

        app.buttons["Log Meditation"].tap()
        XCTAssertEqual(progress.label, "1 of 1 · Weekly")
        app.terminate()
        app.launch()
        XCTAssertTrue(progress.waitForExistence(timeout: 5))
        XCTAssertEqual(progress.label, "1 of 1 · Weekly")
        app.buttons["Undo Meditation"].tap()
        XCTAssertEqual(progress.label, "0 of 1 · Weekly")
    }
}
