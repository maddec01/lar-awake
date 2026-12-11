import Foundation

public enum AwakeState: Equatable, Sendable {
    case off
    case awakeIndefinitely
    case awakeUntil(Date)

    public var isActive: Bool {
        switch self {
        case .off:
            return false
        case .awakeIndefinitely, .awakeUntil:
            return true
        }
    }

    public func statusText(
        now: Date = Date(),
        calendar: Calendar = .current,
        locale: Locale = .current
    ) -> String {
        switch self {
        case .off:
            return "Off"
        case .awakeIndefinitely:
            return "Awake indefinitely"
        case let .awakeUntil(endDate):
            let timeFormatter = DateFormatter()
            timeFormatter.calendar = calendar
            timeFormatter.locale = locale
            timeFormatter.timeZone = calendar.timeZone
            timeFormatter.dateStyle = .none
            timeFormatter.timeStyle = .short

            if calendar.isDate(endDate, inSameDayAs: now) {
                return "Awake until \(timeFormatter.string(from: endDate))"
            }

            if let tomorrow = calendar.date(byAdding: .day, value: 1, to: now),
               calendar.isDate(endDate, inSameDayAs: tomorrow) {
                return "Awake until tomorrow, \(timeFormatter.string(from: endDate))"
            }

            let dateFormatter = DateFormatter()
            dateFormatter.calendar = calendar
            dateFormatter.locale = locale
            dateFormatter.timeZone = calendar.timeZone
            dateFormatter.setLocalizedDateFormatFromTemplate("MMM d")
            return "Awake until \(dateFormatter.string(from: endDate)), \(timeFormatter.string(from: endDate))"
        }
    }
}
