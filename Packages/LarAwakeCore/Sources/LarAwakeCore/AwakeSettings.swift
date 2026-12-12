import Foundation

public enum MenuBarIconStyle: String, CaseIterable, Codable, Sendable {
    case clamshell
    case ember
    case surge
    case coffee
    case daylight
    case lookout

    public var displayName: String {
        switch self {
        case .clamshell: return "Clamshell"
        case .ember: return "Ember"
        case .surge: return "Surge"
        case .coffee: return "Coffee"
        case .daylight: return "Daylight"
        case .lookout: return "Lookout"
        }
    }
}

public struct AwakeSettings: Equatable, Sendable {
    public var defaultDuration: AwakeDuration
    public var menuBarIconStyle: MenuBarIconStyle
    public var keepAwakeWithLidClosed: Bool
    public var turnOnAtLaunch: Bool
    public var automaticallyChecksForUpdates: Bool

    public init(
        defaultDuration: AwakeDuration = .indefinite,
        menuBarIconStyle: MenuBarIconStyle = .clamshell,
        keepAwakeWithLidClosed: Bool = false,
        turnOnAtLaunch: Bool = false,
        automaticallyChecksForUpdates: Bool = true
    ) {
        self.defaultDuration = defaultDuration
        self.menuBarIconStyle = menuBarIconStyle
        self.keepAwakeWithLidClosed = keepAwakeWithLidClosed
        self.turnOnAtLaunch = turnOnAtLaunch
        self.automaticallyChecksForUpdates = automaticallyChecksForUpdates
    }
}

public final class SettingsStore {
    public enum Key {
        public static let defaultDurationMode = "defaultDurationMode"
        public static let defaultDurationValue = "defaultDurationValue"
        public static let defaultDurationUnit = "defaultDurationUnit"
        public static let menuBarIconStyle = "menuBarIconStyle"
        public static let keepAwakeWithLidClosed = "keepAwakeWithLidClosed"
        public static let turnOnAtLaunch = "turnOnAtLaunch"
        public static let automaticallyChecksForUpdates = "automaticallyChecksForUpdates"
        public static let lastCustomDurationValue = "lastCustomDurationValue"
        public static let lastCustomDurationUnit = "lastCustomDurationUnit"
    }

    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    public func load() -> AwakeSettings {
        let mode = defaults.string(forKey: Key.defaultDurationMode) ?? "indefinite"
        let duration: AwakeDuration
        if mode == "interval",
           let rawUnit = defaults.string(forKey: Key.defaultDurationUnit),
           let unit = DurationUnit(rawValue: rawUnit) {
            let value = defaults.integer(forKey: Key.defaultDurationValue)
            duration = value > 0 ? .interval(value, unit) : .indefinite
        } else {
            duration = .indefinite
        }

        let iconStyle = defaults.string(forKey: Key.menuBarIconStyle)
            .flatMap(MenuBarIconStyle.init(rawValue:)) ?? .clamshell

        let autoUpdates: Bool
        if defaults.object(forKey: Key.automaticallyChecksForUpdates) == nil {
            autoUpdates = true
        } else {
            autoUpdates = defaults.bool(forKey: Key.automaticallyChecksForUpdates)
        }

        return AwakeSettings(
            defaultDuration: duration,
            menuBarIconStyle: iconStyle,
            keepAwakeWithLidClosed: defaults.bool(forKey: Key.keepAwakeWithLidClosed),
            turnOnAtLaunch: defaults.bool(forKey: Key.turnOnAtLaunch),
            automaticallyChecksForUpdates: autoUpdates
        )
    }

    public func save(_ settings: AwakeSettings) {
        switch settings.defaultDuration {
        case .indefinite:
            defaults.set("indefinite", forKey: Key.defaultDurationMode)
            defaults.removeObject(forKey: Key.defaultDurationValue)
            defaults.removeObject(forKey: Key.defaultDurationUnit)
        case let .interval(value, unit):
            defaults.set("interval", forKey: Key.defaultDurationMode)
            defaults.set(max(1, value), forKey: Key.defaultDurationValue)
            defaults.set(unit.rawValue, forKey: Key.defaultDurationUnit)
        }
        defaults.set(settings.menuBarIconStyle.rawValue, forKey: Key.menuBarIconStyle)
        defaults.set(settings.keepAwakeWithLidClosed, forKey: Key.keepAwakeWithLidClosed)
        defaults.set(settings.turnOnAtLaunch, forKey: Key.turnOnAtLaunch)
        defaults.set(settings.automaticallyChecksForUpdates, forKey: Key.automaticallyChecksForUpdates)
    }

    public func loadLastCustomDuration() -> (value: Int, unit: DurationUnit) {
        let value = defaults.integer(forKey: Key.lastCustomDurationValue)
        let unit = defaults.string(forKey: Key.lastCustomDurationUnit).flatMap(DurationUnit.init(rawValue:)) ?? .minutes
        return (value > 0 ? value : 45, unit)
    }

    public func saveLastCustomDuration(value: Int, unit: DurationUnit) {
        defaults.set(max(1, value), forKey: Key.lastCustomDurationValue)
        defaults.set(unit.rawValue, forKey: Key.lastCustomDurationUnit)
    }
}
