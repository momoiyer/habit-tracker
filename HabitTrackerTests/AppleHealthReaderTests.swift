import Foundation
import XCTest
@testable import HabitTracker

final class AppleHealthReaderTests: XCTestCase {
    func testOverlappingSleepSourcesCountOnceAndKeepGaps() {
        let origin = Date(timeIntervalSinceReferenceDate: 0)
        func interval(_ start: TimeInterval, _ end: TimeInterval) -> DateInterval {
            DateInterval(start: origin + start, end: origin + end)
        }

        XCTAssertEqual(
            AppleHealthReader.asleepDuration([
                interval(0, 100), interval(50, 150), interval(180, 240)
            ], within: interval(20, 200)),
            150
        )
        XCTAssertNil(AppleHealthReader.asleepDuration([interval(0, 10)], within: interval(10, 20)))
    }
}
