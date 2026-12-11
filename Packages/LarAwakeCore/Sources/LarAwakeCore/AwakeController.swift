import Foundation

public final class AwakeController {
    public private(set) var state: AwakeState = .off
    public private(set) var settings: AwakeSettings

    public var onStateChange: ((AwakeState) -> Void)?
    public var onSettingsChange: ((AwakeSettings) -> Void)?
    public var onError: ((Error) -> Void)?

    private let settingsStore: SettingsStore
    private let assertions: PowerAssertionManaging
    private let lidSleep: LidSleepManaging
    private let timer: OneShotTimerScheduling
    private let clock: ClockProviding

    private var lidSleepActive = false

    public init(
        settingsStore: SettingsStore,
        assertions: PowerAssertionManaging,
        lidSleep: LidSleepManaging,
        timer: OneShotTimerScheduling,
        clock: ClockProviding = SystemClock()
    ) {
        self.settingsStore = settingsStore
        self.settings = settingsStore.load()
        self.assertions = assertions
        self.lidSleep = lidSleep
        self.timer = timer
        self.clock = clock
    }

    public func handleAppLaunch() {
        if settings.turnOnAtLaunch {
            turnOn(duration: settings.defaultDuration)
        }
    }

    public func toggle() {
        if state.isActive {
            turnOff()
        } else {
            turnOn(duration: settings.defaultDuration)
        }
    }

    public func turnOn(duration: AwakeDuration) {
        guard duration.isValid else {
            turnOff()
            return
        }

        timer.cancel()

        do {
            try assertions.acquire()
        } catch {
            onError?(error)
            return
        }

        let nextState: AwakeState
        if let interval = duration.timeInterval {
            let endDate = clock.now().addingTimeInterval(interval)
            nextState = .awakeUntil(endDate)
            timer.schedule(until: endDate) { [weak self] in
                guard let self else { return }
                if self.state == .awakeUntil(endDate) {
                    self.turnOff()
                }
            }
        } else {
            nextState = .awakeIndefinitely
        }

        state = nextState

        if settings.keepAwakeWithLidClosed && !lidSleepActive {
            lidSleepActive = true
            lidSleep.setSleepDisabled(true) { [weak self] result in
                if case let .failure(error) = result {
                    self?.lidSleepActive = false
                    self?.onError?(error)
                }
            }
        }

        onStateChange?(state)
    }

    public func turnOff() {
        timer.cancel()
        assertions.release()

        if lidSleepActive {
            lidSleepActive = false
            lidSleep.setSleepDisabled(false) { [weak self] result in
                if case let .failure(error) = result {
                    self?.onError?(error)
                }
            }
        }

        if state != .off {
            state = .off
            onStateChange?(.off)
        }
    }

    public func handleManualSleep() {
        guard state.isActive || lidSleepActive else { return }
        timer.cancel()
        assertions.release()
        if lidSleepActive {
            lidSleepActive = false
            lidSleep.clearSleepDisabledSynchronously()
        }
        state = .off
        onStateChange?(.off)
    }

    public func handleApplicationWillTerminate() {
        timer.cancel()
        assertions.release()
        if lidSleepActive {
            lidSleepActive = false
            lidSleep.clearSleepDisabledSynchronously()
        }
        state = .off
    }

    public func updateSettings(_ newSettings: AwakeSettings) {
        let previous = settings
        settings = newSettings
        settingsStore.save(newSettings)
        onSettingsChange?(newSettings)

        guard state.isActive else { return }

        if !previous.keepAwakeWithLidClosed && newSettings.keepAwakeWithLidClosed {
            lidSleepActive = true
            lidSleep.setSleepDisabled(true) { [weak self] result in
                if case let .failure(error) = result {
                    self?.lidSleepActive = false
                    self?.onError?(error)
                }
            }
        } else if previous.keepAwakeWithLidClosed && !newSettings.keepAwakeWithLidClosed && lidSleepActive {
            lidSleepActive = false
            lidSleep.setSleepDisabled(false) { [weak self] result in
                if case let .failure(error) = result {
                    self?.onError?(error)
                }
            }
        }
    }

    public func menuModel(
        now: Date? = nil,
        calendar: Calendar = .current,
        locale: Locale = .current
    ) -> MenuModel {
        MenuModel.build(
            state: state,
            settings: settings,
            now: now ?? clock.now(),
            calendar: calendar,
            locale: locale
        )
    }
}
