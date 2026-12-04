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
}
