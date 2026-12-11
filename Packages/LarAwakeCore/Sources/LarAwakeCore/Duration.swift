import Foundation

public enum DurationUnit: String, CaseIterable, Codable, Sendable {
    case minutes
    case hours
    case days

    public var secondsPerUnit: TimeInterval {
        switch self {
        case .minutes: return 60
        case .hours: return 3_600
        case .days: return 86_400
        }
    }

    public var shortLabel: String {
        switch self {
        case .minutes: return "min"
        case .hours: return "h"
        case .days: return "day"
        }
    }

    public func label(for value: Int) -> String {
        switch self {
        case .minutes: return value == 1 ? "Minute" : "Minutes"
        case .hours: return value == 1 ? "Hour" : "Hours"
        case .days: return value == 1 ? "Day" : "Days"
        }
    }

    public func compactLabel(for value: Int) -> String {
        switch self {
        case .minutes: return "\(value) min"
        case .hours: return "\(value) h"
        case .days: return value == 1 ? "1 day" : "\(value) days"
        }
    }
}

public enum AwakeDuration: Equatable, Hashable, Codable, Sendable {
    case indefinite
    case interval(Int, DurationUnit)

    public static func minutes(_ value: Int) -> AwakeDuration {
        .interval(max(1, value), .minutes)
    }

    public static func hours(_ value: Int) -> AwakeDuration {
        .interval(max(1, value), .hours)
    }

    public static func days(_ value: Int) -> AwakeDuration {
        .interval(max(1, value), .days)
    }

    public static let presets: [AwakeDuration] = [
        .minutes(15),
        .minutes(30),
        .hours(1),
        .hours(2),
        .hours(5),
        .days(1),
        .indefinite,
    ]

    public var timeInterval: TimeInterval? {
        switch self {
        case .indefinite:
            return nil
        case let .interval(value, unit):
            guard value > 0 else { return nil }
            return TimeInterval(value) * unit.secondsPerUnit
        }
    }

    public var isValid: Bool {
        switch self {
        case .indefinite:
            return true
        case let .interval(value, _):
            return value > 0
        }
    }

    public var displayTitle: String {
        switch self {
        case .indefinite:
            return "Indefinitely"
        case let .interval(value, unit):
            return unit.compactLabel(for: value)
        }
    }

    public var menuTitle: String {
        switch self {
        case .indefinite:
            return "Indefinitely"
        case let .interval(value, unit):
            return "\(value) \(unit.label(for: value))"
        }
    }
}
