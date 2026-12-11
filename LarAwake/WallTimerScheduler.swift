import Foundation
import LarAwakeCore

/// Schedules a single one-shot wall-clock timer to the target end date.
/// No repeating timer or polling runs while awake or off.
final class WallTimerScheduler: OneShotTimerScheduling {
    private var source: DispatchSourceTimer?

    deinit {
        cancel()
    }

    func schedule(until date: Date, handler: @escaping () -> Void) {
        cancel()

        let remaining = date.timeIntervalSinceNow
        guard remaining > 0 else {
            DispatchQueue.main.async(execute: handler)
            return
        }

        let timer = DispatchSource.makeTimerSource(flags: [], queue: .main)
        let wallDeadline = DispatchWallTime.now() + remaining
        timer.schedule(wallDeadline: wallDeadline, repeating: .never, leeway: .seconds(1))
        timer.setEventHandler { [weak self] in
            self?.cancel()
            handler()
        }
        source = timer
        timer.resume()
    }

    func cancel() {
        source?.cancel()
        source = nil
    }
}
