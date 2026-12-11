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
    private let iconStylePicker = NSPopUpButton()

    private let lidClosedSwitch = NSSwitch()
    private let lidClosedNote = NSTextField(wrappingLabelWithString: "")
    private let openLoginItemsButton = NSButton(title: "Open System Settings…", target: nil, action: nil)

    private let openAtLoginSwitch = NSSwitch()
    private let turnOnAtLaunchSwitch = NSSwitch()
    private let autoUpdatesSwitch = NSSwitch()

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
            contentRect: NSRect(x: 0, y: 0, width: 440, height: 400),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        window.title = "Lar Awake Settings"
        window.isReleasedWhenClosed = false

        super.init(window: window)
        buildUI()
        syncFromState()
        window.center()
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

        for choice in durationChoices {
            defaultDurationPopup.addItem(withTitle: choice?.menuTitle ?? "Custom…")
        }
        defaultDurationPopup.target = self
        defaultDurationPopup.action = #selector(defaultDurationPopupChanged)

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

        customValueField.setAccessibilityLabel("Duration")
        customStepper.setAccessibilityLabel("Adjust duration")
        customUnitPopup.setAccessibilityLabel("Duration unit")
        let customInputs = NSStackView(views: [customValueField, customStepper, customUnitPopup])
        customInputs.spacing = 6
        customDurationRow.alignment = .centerY
        customDurationRow.heightAnchor.constraint(equalToConstant: 36).isActive = true
        customDurationRow.addArrangedSubview(NSView())
        customDurationRow.addArrangedSubview(customInputs)
        customInputs.setContentHuggingPriority(.required, for: .horizontal)
        customDurationRow.edgeInsets = NSEdgeInsets(top: 0, left: 0, bottom: 10, right: 14)

        for style in MenuBarIconStyle.allCases {
            iconStylePicker.addItem(withTitle: style.displayName)
            iconStylePicker.lastItem?.image = StatusIcon.preview(for: style)
            iconStylePicker.lastItem?.representedObject = style
        }
        iconStylePicker.toolTip = "Each style shows the off icon followed by the on icon."
        iconStylePicker.widthAnchor.constraint(lessThanOrEqualToConstant: 220).isActive = true
        iconStylePicker.target = self
        iconStylePicker.action = #selector(iconStyleChanged)

        lidClosedSwitch.target = self
        lidClosedSwitch.action = #selector(lidClosedToggled)

        lidClosedNote.font = .systemFont(ofSize: 11)
        lidClosedNote.textColor = .secondaryLabelColor
        lidClosedNote.preferredMaxLayoutWidth = 354

        openLoginItemsButton.bezelStyle = .rounded
        openLoginItemsButton.controlSize = .small
        openLoginItemsButton.target = self
        openLoginItemsButton.action = #selector(openLoginItemsClicked)

        let lidNoteStack = NSStackView(views: [lidClosedNote, openLoginItemsButton])
        lidNoteStack.orientation = .vertical
        lidNoteStack.alignment = .leading
        lidNoteStack.spacing = 6
        lidNoteStack.edgeInsets = NSEdgeInsets(top: 0, left: 14, bottom: 12, right: 14)

        openAtLoginSwitch.target = self
        openAtLoginSwitch.action = #selector(openAtLoginToggled)

        turnOnAtLaunchSwitch.target = self
        turnOnAtLaunchSwitch.action = #selector(turnOnAtLaunchToggled)

        autoUpdatesSwitch.target = self
        autoUpdatesSwitch.action = #selector(autoUpdatesToggled)

        let stack = NSStackView()
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 18
        stack.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(stack)

        let awake = group("Keep Awake", [
            row("Default duration", defaultDurationPopup),
            customDurationRow,
            separator(),
            row("Keep awake with the lid closed", lidClosedSwitch),
            lidNoteStack,
        ])
        let general = group("General", [
            row("Menu bar icon", iconStylePicker),
            separator(),
            row("Open at login", openAtLoginSwitch),
            separator(),
            row("Turn on when Lar Awake opens", turnOnAtLaunchSwitch),
            separator(),
            row("Check for updates automatically", autoUpdatesSwitch),
        ])
        for section in [awake, general] {
            stack.addArrangedSubview(section)
            section.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true
        }
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 16),
            stack.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 20),
            stack.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -20),
            stack.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -20),
            stack.widthAnchor.constraint(equalToConstant: 400),
        ])
    }

    private func row(_ title: String, _ control: NSControl) -> NSView {
        control.setAccessibilityLabel(title)
        control.setContentHuggingPriority(.required, for: .horizontal)
        let row = NSStackView(views: [NSTextField(labelWithString: title), NSView(), control])
        row.alignment = .centerY
        row.edgeInsets = NSEdgeInsets(top: 0, left: 14, bottom: 0, right: 14)
        row.heightAnchor.constraint(equalToConstant: 44).isActive = true
        return row
    }

    private func separator() -> NSBox {
        let line = NSBox()
        line.boxType = .separator
        return line
    }

    private func group(_ title: String, _ rows: [NSView]) -> NSView {
        let heading = NSTextField(labelWithString: title)
        heading.font = .systemFont(ofSize: 13, weight: .semibold)
        let box = NSBox()
        box.boxType = .custom
        box.titlePosition = .noTitle
        box.cornerRadius = 12
        box.borderColor = .separatorColor
        box.borderWidth = 1
        box.fillColor = .quaternarySystemFill
        box.contentViewMargins = .zero
        let body = NSStackView(views: rows)
        body.orientation = .vertical
        body.alignment = .leading
        body.spacing = 0
        let content = box.contentView!
        content.addSubview(body)
        body.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            body.topAnchor.constraint(equalTo: content.topAnchor),
            body.bottomAnchor.constraint(equalTo: content.bottomAnchor),
            body.leadingAnchor.constraint(equalTo: content.leadingAnchor),
            body.trailingAnchor.constraint(equalTo: content.trailingAnchor),
        ])
        for row in rows {
            row.widthAnchor.constraint(equalTo: body.widthAnchor).isActive = true
        }
        let section = NSStackView(views: [heading, box])
        section.orientation = .vertical
        section.alignment = .leading
        section.spacing = 8
        box.widthAnchor.constraint(equalTo: section.widthAnchor).isActive = true
        return section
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

        iconStylePicker.selectItem(withTitle: settings.menuBarIconStyle.displayName)

        lidClosedSwitch.state = settings.keepAwakeWithLidClosed ? .on : .off
        updateLidClosedStatusNote(errorMessage: nil)

        openAtLoginSwitch.state = isLoginItemEnabled() ? .on : .off
        turnOnAtLaunchSwitch.state = settings.turnOnAtLaunch ? .on : .off
        autoUpdatesSwitch.state = settings.automaticallyChecksForUpdates ? .on : .off
        fitWindow()
    }

    private func fitWindow() {
        guard let window, let content = window.contentView else { return }
        content.layoutSubtreeIfNeeded()
        let top = window.frame.maxY
        window.setContentSize(content.fittingSize)
        window.setFrameTopLeftPoint(NSPoint(x: window.frame.minX, y: top))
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
            lidClosedNote.stringValue = "Requires one-time administrator approval. Sleep resumes when you turn Lar Awake off or quit."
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
            lidClosedNote.stringValue = "Turn this setting off and on to register the helper. A signed build is required."
            openLoginItemsButton.isHidden = true
        @unknown default:
            lidClosedNote.stringValue = ""
            openLoginItemsButton.isHidden = true
        }
    }

    // MARK: - Actions

    @objc private func defaultDurationPopupChanged() {
        defer { fitWindow() }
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
        guard let style = iconStylePicker.selectedItem?.representedObject as? MenuBarIconStyle else { return }
        var updated = controller.settings
        updated.menuBarIconStyle = style
        controller.updateSettings(updated)
    }

    @objc private func lidClosedToggled() {
        let wantsLidClosed = lidClosedSwitch.state == .on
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
                lidClosedSwitch.state = .off
                errorMessage = error.localizedDescription
            }
        } else {
            updated.keepAwakeWithLidClosed = false
        }

        controller.updateSettings(updated)
        updateLidClosedStatusNote(errorMessage: errorMessage)
        fitWindow()
    }

    @objc private func openLoginItemsClicked() {
        lidSleepClient.openSystemSettings()
    }

    @objc private func openAtLoginToggled() {
        let wantsEnabled = openAtLoginSwitch.state == .on
        if let error = setLoginItemEnabled(wantsEnabled) {
            openAtLoginSwitch.state = isLoginItemEnabled() ? .on : .off
            presentErrorAlert(title: "Could not update Open at Login", message: error.localizedDescription)
        }
    }

    @objc private func turnOnAtLaunchToggled() {
        var updated = controller.settings
        updated.turnOnAtLaunch = turnOnAtLaunchSwitch.state == .on
        controller.updateSettings(updated)
    }

    @objc private func autoUpdatesToggled() {
        let enabled = autoUpdatesSwitch.state == .on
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
