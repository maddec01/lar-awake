import Foundation

public struct MenuModel: Equatable, Sendable {
    public let statusTitle: String
    public let toggleTitle: String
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
        let toggleTitle = isActive ? "Turn Off" : "Turn On"
        let tooltip: String
        let accessibilityLabel: String
        if isActive {
            tooltip = "Lar Awake: \(statusTitle) — Click to turn off, right-click for menu"
            accessibilityLabel = "Lar Awake — \(statusTitle)"
        } else {
            tooltip = "Lar Awake: Off — Click to keep awake (\(settings.defaultDuration.displayTitle)), right-click for menu"
            accessibilityLabel = "Lar Awake — Off"
        }

        return MenuModel(
            statusTitle: statusTitle,
            toggleTitle: toggleTitle,
            isActive: isActive,
            iconStyle: settings.menuBarIconStyle,
            presets: AwakeDuration.presets,
            defaultDuration: settings.defaultDuration,
            tooltip: tooltip,
            accessibilityLabel: accessibilityLabel
        )
    }
}
