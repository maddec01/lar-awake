import Foundation

public protocol PowerAssertionManaging: AnyObject {
    var isHoldingAssertions: Bool { get }
    func acquire() throws
    func release()
}

public protocol LidSleepManaging: AnyObject {
    func setSleepDisabled(_ disabled: Bool, completion: @escaping (Result<Void, Error>) -> Void)
    func clearSleepDisabledSynchronously()
}

public protocol OneShotTimerScheduling: AnyObject {
    func schedule(until date: Date, handler: @escaping () -> Void)
    func cancel()
}

public protocol ClockProviding {
    func now() -> Date
}

public struct SystemClock: ClockProviding {
    public init() {}
    public func now() -> Date { Date() }
}
