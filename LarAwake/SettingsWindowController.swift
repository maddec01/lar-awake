import AppKit
import LarAwakeCore
import ServiceManagement

final class SettingsWindowController: NSWindowController {
    private let controller: AwakeController
    private let lidSleepClient: XPCLidSleepClient
    private let isLoginItemEnabled: () -> Bool
    private let setLoginItemEnabled: (Bool) -> Error?
    private let setAutomaticUpdates: (Bool) -> Void

    private let defaultDurationPopup = NSPopUpButton()
    private let customDurationRow = NSStackView()
    private let customValueField = NSTextField()
    private let customStepper = NSStepper()
    private let customUnitPopup = NSPopUpButton()
    private let iconStylePopup = NSPopUpButton()

    private let lidClosedCheckbox = NSButton(checkboxWithTitle: "Keep awake with the lid closed", target: nil, action: nil)
    private let lidClosedNote = NSTextField(wrappingLabelWithString: "")
    private let openLoginItemsButton = NSButton(title: "Open System Settings…", target: nil, action: nil)

    private let openAtLoginCheckbox = NSButton(checkboxWithTitle: "Open Lar Awake at login", target: nil, action: nil)
    private let turnOnAtLaunchCheckbox = NSButton(checkboxWithTitle: "Turn on when Lar Awake opens", target: nil, action: nil)
    private let autoUpdatesCheckbox = NSButton(checkboxWithTitle: "Check for updates automatically", target: nil, action: nil)

    private let durationChoices: [AwakeDuration?] = [
        .indefinite,
        .minutes(15),
        .minutes(30),
        .hours(1),
        .hours(2),
        .hours(5),
        .days(1),
        nil, // Custom
    ]

    init(
        controller: AwakeController,
        lidSleepClient: XPCLidSleepClient,
        isLoginItemEnabled: @escaping () -> Bool,
        setLoginItemEnabled: @escaping (Bool) -> Error?,
        setAutomaticUpdates: @escaping (Bool) -> Void
    ) {
        self.controller = controller
        self.lidSleepClient = lidSleepClient
        self.isLoginItemEnabled = isLoginItemEnabled
        self.setLoginItemEnabled = setLoginItemEnabled
        self.setAutomaticUpdates = setAutomaticUpdates

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 420, height: 340),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        window.title = "Lar Awake Settings"
        window.isReleasedWhenClosed = false
        window.center()

        super.init(window: window)
        buildUI()
        syncFromState()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func present() {
        syncFromState()
        NSApp.activate(ignoringOtherApps: true)
        showWindow(nil)
        window?.makeKeyAndOrderFront(nil)
    }

    private func buildUI() {
        guard let contentView = window?.contentView else { return }

        let durationLabel = NSTextField(labelWithString: "Default duration:")
        durationLabel.font = .systemFont(ofSize: 13)

        for choice in durationChoices {
            defaultDurationPopup.addItem(withTitle: choice?.menuTitle ?? "Custom…")
        }
        defaultDurationPopup.target = self
        defaultDurationPopup.action = #selector(defaultDurationPopupChanged)

        let durationHeaderRow = NSStackView(views: [durationLabel, defaultDurationPopup])
        durationHeaderRow.orientation = .horizontal
        durationHeaderRow.alignment = .centerY
        durationHeaderRow.spacing = 10

        let formatter = NumberFormatter()
        formatter.numberStyle = .none
        formatter.minimum = 1
        formatter.maximum = 9999
        formatter.allowsFloats = false

        customValueField.formatter = formatter
        customValueField.alignment = .right
        customValueField.translatesAutoresizingMaskIntoConstraints = false
        customValueField.widthAnchor.constraint(equalToConstant: 64).isActive = true
        customValueField.target = self
        customValueField.action = #selector(customDefaultDurationChanged)

        customStepper.minValue = 1
        customStepper.maxValue = 9999
        customStepper.increment = 1
        customStepper.valueWraps = false
        customStepper.target = self
        customStepper.action = #selector(customStepperChanged)

        for unit in DurationUnit.allCases {
            customUnitPopup.addItem(withTitle: unit.label(for: 2))
        }
        customUnitPopup.target = self
        customUnitPopup.action = #selector(customDefaultDurationChanged)

        let customIndent = NSView()
        customIndent.translatesAutoresizingMaskIntoConstraints = false
        customIndent.widthAnchor.constraint(equalToConstant: 112).isActive = true

        customDurationRow.setViews([customIndent, customValueField, customStepper, customUnitPopup], in: .leading)
        customDurationRow.orientation = .horizontal
        customDurationRow.alignment = .centerY
        customDurationRow.spacing = 6

        let iconLabel = NSTextField(labelWithString: "Menu bar icon:")
        iconLabel.font = .systemFont(ofSize: 13)

        for style in MenuBarIconStyle.allCases {
            iconStylePopup.addItem(withTitle: style.displayName)
            if let item = iconStylePopup.lastItem {
                item.image = StatusIcon.image(active: true, style: style)
            }
        }
        iconStylePopup.target = self
        iconStylePopup.action = #selector(iconStyleChanged)

        let iconRow = NSStackView(views: [iconLabel, iconStylePopup])
        iconRow.orientation = .horizontal
        iconRow.alignment = .centerY
        iconRow.spacing = 10

        lidClosedCheckbox.target = self
        lidClosedCheckbox.action = #selector(lidClosedToggled)

        lidClosedNote.font = .systemFont(ofSize: 11)
        lidClosedNote.textColor = .secondaryLabelColor
        lidClosedNote.maximumNumberOfLines = 3
        lidClosedNote.preferredMaxLayoutWidth = 356

        openLoginItemsButton.bezelStyle = .rounded
        openLoginItemsButton.controlSize = .small
        openLoginItemsButton.target = self
        openLoginItemsButton.action = #selector(openLoginItemsClicked)

        let lidNoteStack = NSStackView(views: [lidClosedNote, openLoginItemsButton])
        lidNoteStack.orientation = .vertical
        lidNoteStack.alignment = .leading
        lidNoteStack.spacing = 6
        lidNoteStack.edgeInsets = NSEdgeInsets(top: 0, left: 20, bottom: 0, right: 0)

        let separator1 = NSBox()
        separator1.boxType = .separator

        openAtLoginCheckbox.target = self
        openAtLoginCheckbox.action = #selector(openAtLoginToggled)

        turnOnAtLaunchCheckbox.target = self
        turnOnAtLaunchCheckbox.action = #selector(turnOnAtLaunchToggled)

        autoUpdatesCheckbox.target = self
        autoUpdatesCheckbox.action = #selector(autoUpdatesToggled)

        let stack = NSStackView(views: [
            durationHeaderRow,
            customDurationRow,
            iconRow,
            separator1,
            lidClosedCheckbox,
            lidNoteStack,
            openAtLoginCheckbox,
            turnOnAtLaunchCheckbox,
            autoUpdatesCheckbox,
        ])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 10
        stack.translatesAutoresizingMaskIntoConstraints = false

        contentView.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 20),
            stack.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 20),
            stack.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -20),
            stack.bottomAnchor.constraint(lessThanOrEqualTo: contentView.bottomAnchor, constant: -20),
            separator1.widthAnchor.constraint(equalTo: stack.widthAnchor),
        ])
    }

    func syncFromState() {
        let settings = controller.settings

        if let presetIndex = durationChoices.firstIndex(where: { $0 == settings.defaultDuration }) {
            defaultDurationPopup.selectItem(at: presetIndex)
            customDurationRow.isHidden = true
        } else {
            defaultDurationPopup.selectItem(at: durationChoices.count - 1)
            customDurationRow.isHidden = false
            if case let .interval(value, unit) = settings.defaultDuration {
                customValueField.integerValue = value
                customStepper.integerValue = value
                if let unitIndex = DurationUnit.allCases.firstIndex(of: unit) {
                    customUnitPopup.selectItem(at: unitIndex)
                }
            }
        }

        if let iconIndex = MenuBarIconStyle.allCases.firstIndex(of: settings.menuBarIconStyle) {
            iconStylePopup.selectItem(at: iconIndex)
        }

        lidClosedCheckbox.state = settings.keepAwakeWithLidClosed ? .on : .off
        updateLidClosedStatusNote(errorMessage: nil)

        openAtLoginCheckbox.state = isLoginItemEnabled() ? .on : .off
        turnOnAtLaunchCheckbox.state = settings.turnOnAtLaunch ? .on : .off
        autoUpdatesCheckbox.state = settings.automaticallyChecksForUpdates ? .on : .off
    }

    private func updateLidClosedStatusNote(errorMessage: String?) {
        let enabled = controller.settings.keepAwakeWithLidClosed
        let status = lidSleepClient.status

        if let errorMessage {
            lidClosedNote.stringValue = errorMessage
            openLoginItemsButton.isHidden = (status != .requiresApproval)
            return
        }

        if !enabled {
            lidClosedNote.stringValue = "Uses a minimal privileged helper (one-time admin approval in System Settings). Clears automatically when Lar Awake turns off or quits."
            openLoginItemsButton.isHidden = true
            return
        }

        switch status {
        case .enabled:
            lidClosedNote.stringValue = "Helper is approved and ready. Sleep is disabled only while Lar Awake is on."
            openLoginItemsButton.isHidden = true
        case .requiresApproval:
            lidClosedNote.stringValue = "Approval required: allow Lar Awake in System Settings → General → Login Items & Extensions."
            openLoginItemsButton.isHidden = false
        case .notRegistered, .notFound:
            lidClosedNote.stringValue = "Helper is not yet registered. Re-toggle to register (requires a signed build)."
            openLoginItemsButton.isHidden = true
        @unknown default:
            lidClosedNote.stringValue = ""
            openLoginItemsButton.isHidden = true
        }
    }

    // MARK: - Actions

    @objc private func defaultDurationPopupChanged() {
        let index = defaultDurationPopup.indexOfSelectedItem
        guard index >= 0 && index < durationChoices.count else { return }

        var updated = controller.settings
        if let preset = durationChoices[index] {
            customDurationRow.isHidden = true
            updated.defaultDuration = preset
            controller.updateSettings(updated)
        } else {
            customDurationRow.isHidden = false
            if case let .interval(value, unit) = updated.defaultDuration {
                customValueField.integerValue = value
                customStepper.integerValue = value
                if let unitIndex = DurationUnit.allCases.firstIndex(of: unit) {
                    customUnitPopup.selectItem(at: unitIndex)
                }
            } else {
                customValueField.integerValue = 45
                customStepper.integerValue = 45
                customUnitPopup.selectItem(at: 0)
                updated.defaultDuration = .minutes(45)
                controller.updateSettings(updated)
            }
        }
    }

    @objc private func customStepperChanged() {
        customValueField.integerValue = customStepper.integerValue
        customDefaultDurationChanged()
    }

    @objc private func customDefaultDurationChanged() {
        let value = max(1, customValueField.integerValue)
        customStepper.integerValue = value
        let unitIndex = max(0, min(customUnitPopup.indexOfSelectedItem, DurationUnit.allCases.count - 1))
        let unit = DurationUnit.allCases[unitIndex]

        var updated = controller.settings
        updated.defaultDuration = .interval(value, unit)
        controller.updateSettings(updated)
    }

    @objc private func iconStyleChanged() {
        let index = iconStylePopup.indexOfSelectedItem
        guard index >= 0 && index < MenuBarIconStyle.allCases.count else { return }
        var updated = controller.settings
        updated.menuBarIconStyle = MenuBarIconStyle.allCases[index]
        controller.updateSettings(updated)
    }

    @objc private func lidClosedToggled() {
        let wantsLidClosed = lidClosedCheckbox.state == .on
        var updated = controller.settings
        var errorMessage: String?

        if wantsLidClosed {
            switch lidSleepClient.registerHelperIfNeeded() {
            case .success(.enabled), .success(.requiresApproval):
                updated.keepAwakeWithLidClosed = true
            case .success:
                updated.keepAwakeWithLidClosed = true
            case let .failure(error):
                updated.keepAwakeWithLidClosed = false
                lidClosedCheckbox.state = .off
                errorMessage = error.localizedDescription
            }
        } else {
            updated.keepAwakeWithLidClosed = false
        }

        controller.updateSettings(updated)
        updateLidClosedStatusNote(errorMessage: errorMessage)
    }

    @objc private func openLoginItemsClicked() {
        lidSleepClient.openSystemSettings()
    }

    @objc private func openAtLoginToggled() {
        let wantsEnabled = openAtLoginCheckbox.state == .on
        if let error = setLoginItemEnabled(wantsEnabled) {
            openAtLoginCheckbox.state = isLoginItemEnabled() ? .on : .off
            presentErrorAlert(title: "Could not update Open at Login", message: error.localizedDescription)
        }
    }

    @objc private func turnOnAtLaunchToggled() {
        var updated = controller.settings
        updated.turnOnAtLaunch = turnOnAtLaunchCheckbox.state == .on
        controller.updateSettings(updated)
    }

    @objc private func autoUpdatesToggled() {
        let enabled = autoUpdatesCheckbox.state == .on
        var updated = controller.settings
        updated.automaticallyChecksForUpdates = enabled
        controller.updateSettings(updated)
        setAutomaticUpdates(enabled)
    }

    private func presentErrorAlert(title: String, message: String) {
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = title
        alert.informativeText = message
        if let window {
            alert.beginSheetModal(for: window)
        } else {
            alert.runModal()
        }
    }
}
