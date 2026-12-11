import Foundation

public struct MenuModel: Equatable, Sendable {
    public let statusTitle: String
    public let isActive: Bool
    public let iconStyle: MenuBarIconStyle
    public let presets: [AwakeDuration]
    public let defaultDuration: AwakeDuration
    public let tooltip: String
    public let accessibilityLabel: String

    public static func build(
        state: AwakeState,
        settings: AwakeSettings,
        now: Date = Date(),
        calendar: Calendar = .current,
        locale: Locale = .current
    ) -> MenuModel {
        let statusTitle = state.statusText(now: now, calendar: calendar, locale: locale)
        let isActive = state.isActive
        let tooltip = isActive ? "Lar Awake: \(statusTitle)" : "Lar Awake: Off — Default: \(settings.defaultDuration.displayTitle)"
        let accessibilityLabel = "Lar Awake — \(statusTitle)"

        return MenuModel(
            statusTitle: statusTitle,
            isActive: isActive,
            iconStyle: settings.menuBarIconStyle,
            presets: AwakeDuration.presets,
            defaultDuration: settings.defaultDuration,
            tooltip: tooltip,
            accessibilityLabel: accessibilityLabel
        )
    }
}
