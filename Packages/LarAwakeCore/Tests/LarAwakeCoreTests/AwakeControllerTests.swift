import XCTest
@testable import LarAwakeCore

private final class FakeAssertions: PowerAssertionManaging {
    var isHoldingAssertions = false
    var acquireCount = 0
    var releaseCount = 0
    var errorToThrow: Error?

    func acquire() throws {
        acquireCount += 1
        if let errorToThrow {
            throw errorToThrow
        }
        isHoldingAssertions = true
    }

    func release() {
        releaseCount += 1
        isHoldingAssertions = false
    }
}

private final class FakeLidSleep: LidSleepManaging {
    var setCalls: [Bool] = []
    var syncClearCount = 0
    var nextResult: Result<Void, Error> = .success(())

    func setSleepDisabled(_ disabled: Bool, completion: @escaping (Result<Void, Error>) -> Void) {
        setCalls.append(disabled)
        completion(nextResult)
    }

    func clearSleepDisabledSynchronously() {
        syncClearCount += 1
    }
}

private final class FakeTimer: OneShotTimerScheduling {
    var scheduledDate: Date?
    var scheduledHandler: (() -> Void)?
    var scheduleCount = 0
    var cancelCount = 0

    func schedule(until date: Date, handler: @escaping () -> Void) {
        scheduleCount += 1
        scheduledDate = date
        scheduledHandler = handler
    }

    func cancel() {
        cancelCount += 1
        scheduledDate = nil
        scheduledHandler = nil
    }

    func fire() {
        let handler = scheduledHandler
        scheduledDate = nil
        scheduledHandler = nil
        handler?()
    }
}

private final class FakeClock: ClockProviding {
    var current: Date
    init(_ date: Date) { self.current = date }
    func now() -> Date { current }
}

private struct DummyError: Error {}

final class AwakeControllerTests: XCTestCase {
    private var suiteName: String!
    private var defaults: UserDefaults!
    private var store: SettingsStore!
    private var assertions: FakeAssertions!
    private var lidSleep: FakeLidSleep!
    private var timer: FakeTimer!
    private var clock: FakeClock!

    override func setUp() {
        super.setUp()
        suiteName = "works.lar.awake.controller.tests.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)!
        store = SettingsStore(defaults: defaults)
        assertions = FakeAssertions()
        lidSleep = FakeLidSleep()
        timer = FakeTimer()
        clock = FakeClock(Date(timeIntervalSince1970: 1_700_000_000))
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
        super.tearDown()
    }

    private func makeController() -> AwakeController {
        AwakeController(
            settingsStore: store,
            assertions: assertions,
            lidSleep: lidSleep,
            timer: timer,
            clock: clock
        )
    }

    func testToggleIndefiniteHoldsAssertionsWithoutTimer() {
        let controller = makeController()
        XCTAssertEqual(controller.state, .off)

        controller.toggle()
        XCTAssertEqual(controller.state, .awakeIndefinitely)
        XCTAssertTrue(assertions.isHoldingAssertions)
        XCTAssertEqual(timer.scheduleCount, 0)
        XCTAssertEqual(lidSleep.setCalls, [])

        controller.toggle()
        XCTAssertEqual(controller.state, .off)
        XCTAssertFalse(assertions.isHoldingAssertions)
    }

    func testTimedDurationSchedulesSingleOneShotTimerAndTurnsOffOnExpiry() {
        let controller = makeController()
        var states: [AwakeState] = []
        controller.onStateChange = { states.append($0) }

        controller.turnOn(duration: .minutes(30))
        let expectedEnd = clock.current.addingTimeInterval(1_800)

        XCTAssertEqual(controller.state, .awakeUntil(expectedEnd))
        XCTAssertTrue(assertions.isHoldingAssertions)
        XCTAssertEqual(timer.scheduleCount, 1)
        XCTAssertEqual(timer.scheduledDate, expectedEnd)

        timer.fire()
        XCTAssertEqual(controller.state, .off)
        XCTAssertFalse(assertions.isHoldingAssertions)
        XCTAssertEqual(states, [.awakeUntil(expectedEnd), .off])
    }

    func testStaleTimerCallbackDoesNotTurnOffNewSession() {
        let controller = makeController()
        controller.turnOn(duration: .minutes(15))
        let staleHandler = timer.scheduledHandler

        clock.current = clock.current.addingTimeInterval(60)
        controller.turnOn(duration: .hours(2))
        let newEnd = clock.current.addingTimeInterval(7_200)

        staleHandler?()
        XCTAssertEqual(controller.state, .awakeUntil(newEnd))
        XCTAssertTrue(assertions.isHoldingAssertions)
    }

    func testLaunchHonorsTurnOnAtLaunchAndDefaultDuration() {
        store.save(AwakeSettings(defaultDuration: .hours(1), turnOnAtLaunch: true))
        let controller = makeController()

        controller.handleAppLaunch()
        let expectedEnd = clock.current.addingTimeInterval(3_600)
        XCTAssertEqual(controller.state, .awakeUntil(expectedEnd))
        XCTAssertTrue(assertions.isHoldingAssertions)
    }

    func testManualSleepTurnsOffAndClearsLidSleepSynchronously() {
        store.save(AwakeSettings(defaultDuration: .indefinite, keepAwakeWithLidClosed: true))
        let controller = makeController()

        controller.turnOn(duration: .indefinite)
        XCTAssertEqual(lidSleep.setCalls, [true])

        controller.handleManualSleep()
        XCTAssertEqual(controller.state, .off)
        XCTAssertFalse(assertions.isHoldingAssertions)
        XCTAssertEqual(lidSleep.syncClearCount, 1)
    }

    func testWillTerminateReleasesAssertionsAndClearsLidSleep() {
        store.save(AwakeSettings(keepAwakeWithLidClosed: true))
        let controller = makeController()

        controller.turnOn(duration: .hours(2))
        controller.handleApplicationWillTerminate()

        XCTAssertEqual(controller.state, .off)
        XCTAssertFalse(assertions.isHoldingAssertions)
        XCTAssertNil(timer.scheduledDate)
        XCTAssertEqual(lidSleep.syncClearCount, 1)
    }

    func testTogglingLidClosedSettingWhileActiveCallsHelperImmediately() {
        let controller = makeController()
        controller.turnOn(duration: .indefinite)
        XCTAssertEqual(lidSleep.setCalls, [])

        controller.updateSettings(AwakeSettings(keepAwakeWithLidClosed: true))
        XCTAssertEqual(lidSleep.setCalls, [true])

        controller.updateSettings(AwakeSettings(keepAwakeWithLidClosed: false))
        XCTAssertEqual(lidSleep.setCalls, [true, false])
    }

    func testAssertionFailureKeepsStateOffAndReportsError() {
        assertions.errorToThrow = DummyError()
        let controller = makeController()
        var reported = false
        controller.onError = { _ in reported = true }

        controller.turnOn(duration: .minutes(15))
        XCTAssertEqual(controller.state, .off)
        XCTAssertTrue(reported)
        XCTAssertEqual(timer.scheduleCount, 0)
    }
}
