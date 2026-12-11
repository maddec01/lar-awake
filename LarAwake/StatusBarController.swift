import AppKit
import LarAwakeCore

final class StatusBarController: NSObject, NSMenuDelegate {
    private let statusItem: NSStatusItem
    private let controller: AwakeController
    private let onOpenCustomDuration: () -> Void
    private let onOpenSettings: () -> Void
    private let onCheckForUpdates: () -> Void
    private let onAbout: () -> Void
    private let onQuit: () -> Void

    private lazy var menu: NSMenu = {
        let menu = NSMenu()
        menu.delegate = self
        menu.autoenablesItems = false
        return menu
    }()

    init(
        controller: AwakeController,
        onOpenCustomDuration: @escaping () -> Void,
        onOpenSettings: @escaping () -> Void,
        onCheckForUpdates: @escaping () -> Void,
        onAbout: @escaping () -> Void,
        onQuit: @escaping () -> Void
    ) {
        self.statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        self.controller = controller
        self.onOpenCustomDuration = onOpenCustomDuration
        self.onOpenSettings = onOpenSettings
        self.onCheckForUpdates = onCheckForUpdates
        self.onAbout = onAbout
        self.onQuit = onQuit
        super.init()

        if let button = statusItem.button {
            button.target = self
            button.action = #selector(statusItemClicked(_:))
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        }

        updateStatusItem()
    }

    func updateStatusItem() {
        guard let button = statusItem.button else { return }
        let model = controller.menuModel()
        button.image = StatusIcon.image(active: model.isActive, style: model.iconStyle)
        button.imagePosition = .imageOnly
        button.toolTip = model.tooltip
        button.setAccessibilityLabel(model.accessibilityLabel)
    }

    @objc private func statusItemClicked(_ sender: NSStatusBarButton) {
        let event = NSApp.currentEvent
        let openMenu = event?.type == .rightMouseUp
            || event?.modifierFlags.contains(.option) == true
            || event?.modifierFlags.contains(.control) == true

        if openMenu {
            showMenu()
        } else {
            controller.toggle()
        }
    }

    func showMenu() {
        statusItem.menu = menu
        statusItem.button?.performClick(nil)
    }

    // MARK: - NSMenuDelegate

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()

        let model = controller.menuModel()

        let statusLine = NSMenuItem(title: model.statusTitle, action: nil, keyEquivalent: "")
        statusLine.isEnabled = false
        menu.addItem(statusLine)

        let toggleItem = NSMenuItem(title: model.toggleTitle, action: #selector(toggleAwake), keyEquivalent: "")
        toggleItem.target = self
        menu.addItem(toggleItem)

        let durationMenuItem = NSMenuItem(title: "Turn On For", action: nil, keyEquivalent: "")
        let submenu = NSMenu()
        for preset in model.presets {
            let item = NSMenuItem(title: preset.menuTitle, action: #selector(selectPreset(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = preset
            submenu.addItem(item)
        }
        submenu.addItem(.separator())
        let customItem = NSMenuItem(title: "Custom…", action: #selector(openCustomDuration), keyEquivalent: "")
        customItem.target = self
        submenu.addItem(customItem)
        durationMenuItem.submenu = submenu
        menu.addItem(durationMenuItem)

        menu.addItem(.separator())

        let settingsItem = NSMenuItem(title: "Settings…", action: #selector(openSettings), keyEquivalent: ",")
        settingsItem.target = self
        menu.addItem(settingsItem)

        menu.addItem(.separator())

        let updatesItem = NSMenuItem(title: "Check for Updates…", action: #selector(checkForUpdates), keyEquivalent: "")
        updatesItem.target = self
        menu.addItem(updatesItem)

        let aboutItem = NSMenuItem(title: "About Lar Awake", action: #selector(openAbout), keyEquivalent: "")
        aboutItem.target = self
        menu.addItem(aboutItem)

        menu.addItem(.separator())

        let quitItem = NSMenuItem(title: "Quit Lar Awake", action: #selector(quitApp), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)
    }

    func menuDidClose(_ menu: NSMenu) {
        statusItem.menu = nil
    }

    // MARK: - Actions

    @objc private func toggleAwake() {
        controller.toggle()
    }

    @objc private func selectPreset(_ sender: NSMenuItem) {
        guard let duration = sender.representedObject as? AwakeDuration else { return }
        controller.turnOn(duration: duration)
    }

    @objc private func openCustomDuration() {
        onOpenCustomDuration()
    }

    @objc private func openSettings() {
        onOpenSettings()
    }

    @objc private func checkForUpdates() {
        onCheckForUpdates()
    }

    @objc private func openAbout() {
        onAbout()
    }

    @objc private func quitApp() {
        onQuit()
    }
}
