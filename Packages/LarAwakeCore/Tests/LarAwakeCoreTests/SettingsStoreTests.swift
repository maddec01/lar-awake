import XCTest
@testable import LarAwakeCore

final class SettingsStoreTests: XCTestCase {
    private var suiteName: String!
    private var defaults: UserDefaults!
    private var store: SettingsStore!

    override func setUp() {
        super.setUp()
        suiteName = "works.lar.awake.tests.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)!
        store = SettingsStore(defaults: defaults)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
        super.tearDown()
    }

    func testDefaultValuesWhenEmpty() {
        let settings = store.load()
        XCTAssertEqual(settings.defaultDuration, .indefinite)
        XCTAssertEqual(settings.menuBarIconStyle, .clamshell)
        XCTAssertFalse(settings.keepAwakeWithLidClosed)
        XCTAssertFalse(settings.turnOnAtLaunch)
        XCTAssertTrue(settings.automaticallyChecksForUpdates)
    }

    func testRoundTripIntervalDurationAndFlags() {
        let expected = AwakeSettings(
            defaultDuration: .hours(3),
            menuBarIconStyle: .ember,
            keepAwakeWithLidClosed: true,
            turnOnAtLaunch: true,
            automaticallyChecksForUpdates: false
        )
        store.save(expected)
        XCTAssertEqual(store.load(), expected)
    }

    func testMenuBarIconStylePersistenceAndFallback() {
        for style in MenuBarIconStyle.allCases {
            store.save(AwakeSettings(menuBarIconStyle: style))
            XCTAssertEqual(store.load().menuBarIconStyle, style)
        }
        defaults.set("nonexistent-style", forKey: SettingsStore.Key.menuBarIconStyle)
        XCTAssertEqual(store.load().menuBarIconStyle, .clamshell)
    }

    func testRoundTripBackToIndefiniteClearsIntervalKeys() {
        store.save(AwakeSettings(defaultDuration: .days(2)))
        store.save(AwakeSettings(defaultDuration: .indefinite))

        XCTAssertEqual(store.load().defaultDuration, .indefinite)
        XCTAssertNil(defaults.object(forKey: SettingsStore.Key.defaultDurationValue))
        XCTAssertNil(defaults.object(forKey: SettingsStore.Key.defaultDurationUnit))
    }

    func testInvalidStoredDurationFallsBackToIndefinite() {
        defaults.set("interval", forKey: SettingsStore.Key.defaultDurationMode)
        defaults.set(0, forKey: SettingsStore.Key.defaultDurationValue)
        defaults.set("minutes", forKey: SettingsStore.Key.defaultDurationUnit)

        XCTAssertEqual(store.load().defaultDuration, .indefinite)
    }

    func testLastCustomDurationPersistence() {
        let initial = store.loadLastCustomDuration()
        XCTAssertEqual(initial.value, 45)
        XCTAssertEqual(initial.unit, .minutes)

        store.saveLastCustomDuration(value: 3, unit: .days)
        let saved = store.loadLastCustomDuration()
        XCTAssertEqual(saved.value, 3)
        XCTAssertEqual(saved.unit, .days)
    }
}
