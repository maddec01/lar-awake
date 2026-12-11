import AppKit
import LarAwakeCore

final class CustomDurationWindowController: NSWindowController {
    private let settingsStore: SettingsStore
    private let onConfirm: (AwakeDuration) -> Void

    private let valueField = NSTextField()
    private let stepper = NSStepper()
    private let unitPopup = NSPopUpButton()

    init(settingsStore: SettingsStore, onConfirm: @escaping (AwakeDuration) -> Void) {
        self.settingsStore = settingsStore
        self.onConfirm = onConfirm

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 320, height: 132),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        window.title = "Custom Duration"
        window.isReleasedWhenClosed = false
        window.center()

        super.init(window: window)
        buildUI()
        loadInitialValues()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func present() {
        loadInitialValues()
        window?.center()
        NSApp.activate(ignoringOtherApps: true)
        showWindow(nil)
        window?.makeKeyAndOrderFront(nil)
        window?.makeFirstResponder(valueField)
        valueField.selectText(nil)
    }

    private func buildUI() {
        guard let contentView = window?.contentView else { return }

        let prompt = NSTextField(labelWithString: "Keep Mac awake for:")
        prompt.font = .systemFont(ofSize: 13)

        let formatter = NumberFormatter()
        formatter.numberStyle = .none
        formatter.minimum = 1
        formatter.maximum = 9999
        formatter.allowsFloats = false

        valueField.formatter = formatter
        valueField.alignment = .right
        valueField.translatesAutoresizingMaskIntoConstraints = false
        valueField.widthAnchor.constraint(equalToConstant: 72).isActive = true
        valueField.target = self
        valueField.action = #selector(confirmClicked)

        stepper.minValue = 1
        stepper.maxValue = 9999
        stepper.increment = 1
        stepper.valueWraps = false
        stepper.target = self
        stepper.action = #selector(stepperChanged)

        for unit in DurationUnit.allCases {
            unitPopup.addItem(withTitle: unit.label(for: 2))
        }
        unitPopup.translatesAutoresizingMaskIntoConstraints = false
        unitPopup.widthAnchor.constraint(greaterThanOrEqualToConstant: 110).isActive = true

        let inputRow = NSStackView(views: [valueField, stepper, unitPopup])
        inputRow.orientation = .horizontal
        inputRow.alignment = .centerY
        inputRow.spacing = 6

        let cancelButton = NSButton(title: "Cancel", target: self, action: #selector(cancelClicked))
        cancelButton.keyEquivalent = "\u{1b}"

        let confirmButton = NSButton(title: "Turn On", target: self, action: #selector(confirmClicked))
        confirmButton.keyEquivalent = "\r"
        confirmButton.bezelStyle = .rounded

        let buttonRow = NSStackView(views: [cancelButton, confirmButton])
        buttonRow.orientation = .horizontal
        buttonRow.spacing = 8

        let container = NSStackView(views: [prompt, inputRow, buttonRow])
        container.orientation = .vertical
        container.alignment = .leading
        container.spacing = 12
        container.translatesAutoresizingMaskIntoConstraints = false

        contentView.addSubview(container)
        NSLayoutConstraint.activate([
            container.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 18),
            container.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 20),
            container.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -20),
            container.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -18),
            buttonRow.trailingAnchor.constraint(equalTo: container.trailingAnchor),
        ])
    }

    private func loadInitialValues() {
        let last = settingsStore.loadLastCustomDuration()
        valueField.integerValue = last.value
        stepper.integerValue = last.value
        if let index = DurationUnit.allCases.firstIndex(of: last.unit) {
            unitPopup.selectItem(at: index)
        }
    }

    @objc private func stepperChanged() {
        valueField.integerValue = stepper.integerValue
    }

    @objc private func cancelClicked() {
        window?.close()
    }

    @objc private func confirmClicked() {
        let value = max(1, valueField.integerValue)
        let unitIndex = max(0, min(unitPopup.indexOfSelectedItem, DurationUnit.allCases.count - 1))
        let unit = DurationUnit.allCases[unitIndex]
        settingsStore.saveLastCustomDuration(value: value, unit: unit)
        window?.close()
        onConfirm(.interval(value, unit))
    }
}
