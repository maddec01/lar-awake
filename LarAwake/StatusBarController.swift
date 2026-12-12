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

        statusItem.menu = menu
        updateStatusItem()
    }

    func updateStatusItem() {
        guard let button = statusItem.button else { return }
        let model = controller.menuModel()
        button.image = StatusIcon.image(active: model.isActive, style: model.iconStyle)
        button.imagePosition = .imageOnly
        button.toolTip = model.tooltip
        button.setAccessibilityLabel(model.accessibilityLabel)
        updateHeader(model)
    }

    private let awakeSwitch = NSSwitch()
    private let detail = NSTextField(labelWithString: "")

    private func updateHeader(_ model: MenuModel) {
        // Menu windows dim the native switch track even when it’s on.
        awakeSwitch.layer?.backgroundColor = model.isActive ? NSColor.systemBlue.cgColor : nil
        awakeSwitch.state = model.isActive ? .on : .off
        detail.stringValue = model.isActive ? model.statusTitle : "Off · Default: " + model.defaultDuration.displayTitle
        awakeSwitch.setAccessibilityValueDescription(detail.stringValue)
    }

    private lazy var header: NSMenuItem = {
        let title = NSTextField(labelWithString: "Keep Awake")
        title.font = .systemFont(ofSize: 14, weight: .semibold)
        detail.font = .systemFont(ofSize: 12)
        detail.textColor = .secondaryLabelColor
        awakeSwitch.controlSize = .regular
        awakeSwitch.wantsLayer = true
        awakeSwitch.layer?.cornerRadius = awakeSwitch.intrinsicContentSize.height / 2
        awakeSwitch.target = self
        awakeSwitch.action = #selector(toggleAwake)
        awakeSwitch.setAccessibilityLabel(title.stringValue)

        let labels = NSStackView(views: [title, detail])
        labels.orientation = .vertical
        labels.alignment = .leading
        labels.spacing = 2
        let row = NSStackView(views: [labels, NSView(), awakeSwitch])
        row.alignment = .centerY
        row.edgeInsets = NSEdgeInsets(top: 0, left: 16, bottom: 0, right: 16)
        row.heightAnchor.constraint(equalToConstant: 54).isActive = true
        row.frame = NSRect(x: 0, y: 0, width: 260, height: 54)
        row.autoresizingMask = [.width]
        let item = NSMenuItem(title: title.stringValue, action: #selector(toggleAwake), keyEquivalent: "")
        item.target = self
        item.view = row
        return item
    }()

    // MARK: - NSMenuDelegate

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()

        let model = controller.menuModel()

        menu.addItem(header)
        updateHeader(model)
        menu.addItem(.separator())

        @discardableResult
        func add(_ title: String, _ action: Selector?, key: String = "") -> NSMenuItem {
            let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
            item.target = self
            menu.addItem(item)
            return item
        }

        let durationMenuItem = add(model.isActive ? "Change Duration" : "Turn On For", nil)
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

        menu.addItem(.separator())
        add("Settings…", #selector(openSettings), key: ",")
        add("Check for Updates…", #selector(checkForUpdates))
        add("About Lar Awake", #selector(openAbout))
        menu.addItem(.separator())
        add("Quit", #selector(quitApp), key: "q")
    }

    // MARK: - Actions

    @objc private func toggleAwake() {
        menu.cancelTracking()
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
