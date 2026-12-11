import XCTest
@testable import LarAwakeCore

final class DurationTests: XCTestCase {
    func testPresetsMatchSpec() {
        XCTAssertEqual(
            AwakeDuration.presets,
            [
                .minutes(15),
                .minutes(30),
                .hours(1),
                .hours(2),
                .hours(5),
                .days(1),
                .indefinite,
            ]
        )
    }

    func testTimeIntervals() {
        XCTAssertNil(AwakeDuration.indefinite.timeInterval)
        XCTAssertEqual(AwakeDuration.minutes(15).timeInterval, 900)
        XCTAssertEqual(AwakeDuration.hours(2).timeInterval, 7_200)
        XCTAssertEqual(AwakeDuration.days(3).timeInterval, 259_200)
    }

    func testInvalidInterval() {
        let zero = AwakeDuration.interval(0, .minutes)
        let negative = AwakeDuration.interval(-5, .hours)
        XCTAssertFalse(zero.isValid)
        XCTAssertFalse(negative.isValid)
        XCTAssertNil(zero.timeInterval)
        XCTAssertNil(negative.timeInterval)
    }

    func testDisplayAndMenuTitles() {
        XCTAssertEqual(AwakeDuration.indefinite.displayTitle, "Indefinitely")
        XCTAssertEqual(AwakeDuration.minutes(15).displayTitle, "15 min")
        XCTAssertEqual(AwakeDuration.hours(1).displayTitle, "1 h")
        XCTAssertEqual(AwakeDuration.days(1).displayTitle, "1 day")
        XCTAssertEqual(AwakeDuration.days(2).displayTitle, "2 days")

        XCTAssertEqual(AwakeDuration.minutes(1).menuTitle, "1 Minute")
        XCTAssertEqual(AwakeDuration.minutes(30).menuTitle, "30 Minutes")
        XCTAssertEqual(AwakeDuration.hours(1).menuTitle, "1 Hour")
        XCTAssertEqual(AwakeDuration.hours(5).menuTitle, "5 Hours")
        XCTAssertEqual(AwakeDuration.days(1).menuTitle, "1 Day")
        XCTAssertEqual(AwakeDuration.days(4).menuTitle, "4 Days")
        XCTAssertEqual(AwakeDuration.indefinite.menuTitle, "Indefinitely")
    }
}
