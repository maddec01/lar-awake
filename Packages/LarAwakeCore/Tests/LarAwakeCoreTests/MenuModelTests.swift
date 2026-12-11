import XCTest
@testable import LarAwakeCore

final class MenuModelTests: XCTestCase {
    private var utcCalendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        return calendar
    }

    private let enGB = Locale(identifier: "en_GB")

    func testOffMenuModel() {
        let model = MenuModel.build(
            state: .off,
            settings: AwakeSettings(defaultDuration: .hours(2)),
            calendar: utcCalendar,
            locale: enGB
        )
        XCTAssertEqual(model.statusTitle, "Off")
        XCTAssertEqual(model.tooltip, "Lar Awake: Off — Default: 2 h")
        XCTAssertFalse(model.isActive)
        XCTAssertEqual(model.accessibilityLabel, "Lar Awake — Off")
    }

    func testIndefiniteMenuModel() {
        let model = MenuModel.build(
            state: .awakeIndefinitely,
            settings: AwakeSettings(),
            calendar: utcCalendar,
            locale: enGB
        )
        XCTAssertEqual(model.statusTitle, "Awake indefinitely")
        XCTAssertEqual(model.tooltip, "Lar Awake: \(model.statusTitle)")
        XCTAssertTrue(model.isActive)
    }

    func testSameDayTimedStatusTitle() {
        let now = utcCalendar.date(from: DateComponents(year: 2026, month: 12, day: 11, hour: 12, minute: 30))!
        let end = utcCalendar.date(from: DateComponents(year: 2026, month: 12, day: 11, hour: 14, minute: 30))!
        let model = MenuModel.build(
            state: .awakeUntil(end),
            settings: AwakeSettings(),
            now: now,
            calendar: utcCalendar,
            locale: enGB
        )
        XCTAssertEqual(model.statusTitle, "Awake until 14:30")
        XCTAssertEqual(model.tooltip, "Lar Awake: \(model.statusTitle)")
    }

    func testTomorrowTimedStatusTitle() {
        let now = utcCalendar.date(from: DateComponents(year: 2026, month: 12, day: 11, hour: 22, minute: 0))!
        let end = utcCalendar.date(from: DateComponents(year: 2026, month: 12, day: 12, hour: 8, minute: 15))!
        let model = MenuModel.build(
            state: .awakeUntil(end),
            settings: AwakeSettings(),
            now: now,
            calendar: utcCalendar,
            locale: enGB
        )
        XCTAssertEqual(model.statusTitle, "Awake until tomorrow, 08:15")
    }

    func testMultiDayTimedStatusTitle() {
        let now = utcCalendar.date(from: DateComponents(year: 2026, month: 12, day: 11, hour: 10, minute: 0))!
        let end = utcCalendar.date(from: DateComponents(year: 2026, month: 12, day: 14, hour: 10, minute: 0))!
        let model = MenuModel.build(
            state: .awakeUntil(end),
            settings: AwakeSettings(),
            now: now,
            calendar: utcCalendar,
            locale: enGB
        )
        XCTAssertTrue(model.statusTitle.hasPrefix("Awake until "))
        XCTAssertTrue(model.statusTitle.contains("14"))
        XCTAssertTrue(model.statusTitle.contains("10:00"))
    }

    func testHelperCodeSigningRequirementValidation() {
        XCTAssertEqual(
            HelperConstants.codeSigningRequirement(teamIdentifier: "ABCDE12345"),
            #"anchor apple generic and identifier "works.lar.awake" and certificate leaf[subject.OU] = "ABCDE12345""#
        )
        XCTAssertNil(HelperConstants.codeSigningRequirement(teamIdentifier: ""))
        XCTAssertNil(HelperConstants.codeSigningRequirement(teamIdentifier: "short"))
        XCTAssertNil(HelperConstants.codeSigningRequirement(teamIdentifier: "abcde12345"))
        XCTAssertNil(HelperConstants.codeSigningRequirement(teamIdentifier: #"ABCDE1234""#))
    }
}
