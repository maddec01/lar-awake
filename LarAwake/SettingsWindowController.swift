import AppKit
import LarAwakeCore
import ServiceManagement
import SwiftUI

final class SettingsWindowController: NSWindowController {
    private let model: SettingsModel

    init(
        controller: AwakeController,
        lidSleepClient: XPCLidSleepClient,
        isLoginItemEnabled: @escaping () -> Bool,
        setLoginItemEnabled: @escaping (Bool) -> Error?,
        setAutomaticUpdates: @escaping (Bool) -> Void
    ) {
        model = SettingsModel(
            controller: controller,
            lidSleepClient: lidSleepClient,
            isLoginItemEnabled: isLoginItemEnabled,
            setLoginItemEnabled: setLoginItemEnabled,
            setAutomaticUpdates: setAutomaticUpdates
        )
        let window = NSWindow(contentViewController: NSHostingController(rootView: SettingsForm(model: model)))
        window.styleMask = [.titled, .closable]
        window.title = "Lar Awake Settings"
        window.isReleasedWhenClosed = false
        super.init(window: window)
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

    func syncFromState() {
        model.refresh()
    }
}

private final class SettingsModel: ObservableObject {
    private let controller: AwakeController
    let lidSleepClient: XPCLidSleepClient
    private let isLoginItemEnabled: () -> Bool
    private let setLoginItemEnabled: (Bool) -> Error?
    private let setAutomaticUpdates: (Bool) -> Void

    @Published private(set) var settings: AwakeSettings
    @Published private(set) var openAtLogin: Bool
    @Published var loginError: String?
    @Published var helperError: String?
    @Published var customDuration: Bool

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
        settings = controller.settings
        openAtLogin = isLoginItemEnabled()
        customDuration = !AwakeDuration.presets.contains(controller.settings.defaultDuration)
    }

    func refresh() {
        settings = controller.settings
        openAtLogin = isLoginItemEnabled()
        customDuration = !AwakeDuration.presets.contains(settings.defaultDuration)
        helperError = nil
    }

    func binding<Value>(_ key: WritableKeyPath<AwakeSettings, Value>) -> Binding<Value> {
        Binding(get: { self.settings[keyPath: key] }, set: { self.update(key, to: $0) })
    }

    func update<Value>(_ key: WritableKeyPath<AwakeSettings, Value>, to value: Value) {
        var updated = controller.settings
        updated[keyPath: key] = value
        controller.updateSettings(updated)
        settings = controller.settings
    }

    func changeLogin(_ enabled: Bool) {
        loginError = setLoginItemEnabled(enabled)?.localizedDescription
        openAtLogin = isLoginItemEnabled()
    }

    func changeUpdates(_ enabled: Bool) {
        update(\.automaticallyChecksForUpdates, to: enabled)
        setAutomaticUpdates(enabled)
    }

    func changeLidMode(_ enabled: Bool) {
        helperError = nil
        if enabled, case let .failure(error) = lidSleepClient.registerHelperIfNeeded() {
            helperError = error.localizedDescription
            return
        }
        update(\.keepAwakeWithLidClosed, to: enabled)
    }

    var needsApproval: Bool {
        (settings.keepAwakeWithLidClosed || helperError != nil) && lidSleepClient.status == .requiresApproval
    }

    var lidNote: String {
        if let helperError { return helperError }
        guard settings.keepAwakeWithLidClosed else {
            return "Requires one-time administrator approval. Sleep resumes when you turn Lar Awake off or quit."
        }
        switch lidSleepClient.status {
        case .enabled:
            return "Helper is approved and ready. Sleep is disabled only while Lar Awake is on."
        case .requiresApproval:
            return "Allow Lar Awake in System Settings → General → Login Items & Extensions."
        case .notRegistered, .notFound:
            return "Turn this setting off and on to register the helper. A signed build is required."
        @unknown default:
            return ""
        }
    }
}

private struct SettingsForm: View {
    @ObservedObject var model: SettingsModel

    var body: some View {
        Form {
            Section("Keep Awake") {
                Picker("Default duration", selection: durationChoice) {
                    Text("Indefinitely").tag(AwakeDuration.indefinite as AwakeDuration?)
                    ForEach(AwakeDuration.presets.filter { $0 != .indefinite }, id: \.self) { preset in
                        Text(preset.menuTitle).tag(preset as AwakeDuration?)
                    }
                    Text("Custom…").tag(nil as AwakeDuration?)
                }
                if model.customDuration, case let .interval(value, unit) = model.settings.defaultDuration {
                    customInputs(value: value, unit: unit)
                }
                Toggle(isOn: Binding(get: { model.settings.keepAwakeWithLidClosed }, set: model.changeLidMode)) {
                    Text("Keep awake with the lid closed")
                    Text(model.lidNote)
                }
                if model.needsApproval {
                    Button("Open System Settings…", action: model.lidSleepClient.openSystemSettings)
                }
            }

            Section("General") {
                Picker("Menu bar icon", selection: model.binding(\.menuBarIconStyle)) {
                    ForEach(MenuBarIconStyle.allCases, id: \.self) { style in
                        Label {
                            Text(style.displayName)
                        } icon: {
                            Image(nsImage: StatusIcon.preview(for: style))
                        }.tag(style)
                    }
                }
                .help("Each style shows the off icon followed by the on icon.")
                Toggle("Open at login", isOn: Binding(get: { model.openAtLogin }, set: model.changeLogin))
                Toggle("Turn on when Lar Awake opens", isOn: model.binding(\.turnOnAtLaunch))
                Toggle("Check for updates automatically", isOn: Binding(
                    get: { model.settings.automaticallyChecksForUpdates }, set: model.changeUpdates
                ))
            }
        }
        .formStyle(.grouped)
        .toggleStyle(.switch)
        .frame(width: 500, height: 380 + (model.customDuration ? 44 : 0) + (model.needsApproval ? 44 : 0))
        .alert("Could not update Open at Login", isPresented: Binding(
            get: { model.loginError != nil }, set: { if !$0 { model.loginError = nil } }
        )) {
            Button("OK") { model.loginError = nil }
        } message: {
            Text(model.loginError ?? "")
        }
    }

    private var durationChoice: Binding<AwakeDuration?> {
        Binding(get: { model.customDuration ? nil : model.settings.defaultDuration }, set: { choice in
            model.customDuration = choice == nil
            if let choice {
                model.update(\.defaultDuration, to: choice)
            } else if model.settings.defaultDuration == .indefinite {
                model.update(\.defaultDuration, to: .minutes(45))
            }
        })
    }

    private func customInputs(value: Int, unit: DurationUnit) -> some View {
        let duration = model.binding(\.defaultDuration)
        let amount = Binding<Int>(get: {
            guard case let .interval(current, _) = duration.wrappedValue else { return value }
            return current
        }, set: { newValue in
            duration.wrappedValue = .interval(min(9999, max(1, newValue)), unit)
        })
        return HStack(spacing: 8) {
            Button("−") { amount.wrappedValue -= 1 }
                .accessibilityLabel("Decrease duration")
                .disabled(value <= 1)

            TextField("Duration", value: amount, format: .number.grouping(.never))
                .labelsHidden()
                .textFieldStyle(.roundedBorder)
                .multilineTextAlignment(.center)
                .monospacedDigit()
                .frame(width: 60)

            Button("+") { amount.wrappedValue += 1 }
                .accessibilityLabel("Increase duration")
                .disabled(value >= 9999)

            Spacer(minLength: 8)

            Picker("Duration unit", selection: Binding(
                get: { unit }, set: { duration.wrappedValue = .interval(amount.wrappedValue, $0) }
            )) {
                ForEach(DurationUnit.allCases, id: \.self) { unit in
                    Text(unit.label(for: 2)).tag(unit)
                }
            }
            .labelsHidden()
            .pickerStyle(.segmented)
            .fixedSize()
        }
        .buttonStyle(.bordered)
        .buttonRepeatBehavior(.enabled)
    }
}
