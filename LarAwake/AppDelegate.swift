import AppKit
import LarAwakeCore
import ServiceManagement
import Sparkle

final class AppDelegate: NSObject, NSApplicationDelegate {
    private let settingsStore = SettingsStore()
    private let powerAssertions = IOKitPowerAssertionManager()
    private let lidSleepClient = XPCLidSleepClient()
    private let timerScheduler = WallTimerScheduler()

    private lazy var controller = AwakeController(
        settingsStore: settingsStore,
        assertions: powerAssertions,
        lidSleep: lidSleepClient,
        timer: timerScheduler
    )

    private var statusBarController: StatusBarController?
    private var customDurationWindowController: CustomDurationWindowController?
    private var settingsWindowController: SettingsWindowController?
    private var updaterController: SPUStandardUpdaterController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        configureUpdater()

        statusBarController = StatusBarController(
            controller: controller,
            onOpenCustomDuration: { [weak self] in self?.openCustomDuration() },
            onOpenSettings: { [weak self] in self?.openSettings() },
            onCheckForUpdates: { [weak self] in self?.checkForUpdates() },
            onAbout: { [weak self] in self?.openAbout() },
            onQuit: { NSApp.terminate(nil) }
        )

        controller.onStateChange = { [weak self] _ in
            self?.statusBarController?.updateStatusItem()
        }
        controller.onSettingsChange = { [weak self] _ in
            self?.statusBarController?.updateStatusItem()
        }
        controller.onError = { [weak self] error in
            self?.handleControllerError(error)
        }

        NSWorkspace.shared.notificationCenter.addObserver(
            self,
            selector: #selector(systemWillSleep(_:)),
            name: NSWorkspace.willSleepNotification,
            object: nil
        )

        controller.handleAppLaunch()
        statusBarController?.updateStatusItem()
    }

    func applicationWillTerminate(_ notification: Notification) {
        controller.handleApplicationWillTerminate()
    }

    // MARK: - Sparkle Updates

    private var hasConfiguredUpdaterKey: Bool {
        guard let key = Bundle.main.object(forInfoDictionaryKey: "SUPublicEDKey") as? String else {
            return false
        }
        return !key.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private func configureUpdater() {
        let shouldStart = hasConfiguredUpdaterKey
        let updater = SPUStandardUpdaterController(
            startingUpdater: shouldStart,
            updaterDelegate: nil,
            userDriverDelegate: nil
        )
        if shouldStart {
            updater.updater.automaticallyChecksForUpdates = controller.settings.automaticallyChecksForUpdates
        }
        updaterController = updater
    }

    private func checkForUpdates() {
        NSApp.activate(ignoringOtherApps: true)
        guard hasConfiguredUpdaterKey, let updaterController else {
            let alert = NSAlert()
            alert.alertStyle = .informational
            alert.messageText = "Updates Unavailable in Unsigned Builds"
            alert.informativeText = "Automatic updates are enabled in signed Lar Awake releases."
            alert.runModal()
            return
        }
        updaterController.checkForUpdates(nil)
    }

    // MARK: - Sleep & Lifecycle

    @objc private func systemWillSleep(_ notification: Notification) {
        controller.handleManualSleep()
    }

    // MARK: - Windows

    private func openCustomDuration() {
        if customDurationWindowController == nil {
            customDurationWindowController = CustomDurationWindowController(
                settingsStore: settingsStore
            ) { [weak self] duration in
                self?.controller.turnOn(duration: duration)
            }
        }
        customDurationWindowController?.present()
    }

    private func openSettings() {
        if settingsWindowController == nil {
            settingsWindowController = SettingsWindowController(
                controller: controller,
                lidSleepClient: lidSleepClient,
                isLoginItemEnabled: {
                    SMAppService.mainApp.status == .enabled
                },
                setLoginItemEnabled: { enabled in
                    do {
                        if enabled {
                            try SMAppService.mainApp.register()
                        } else {
                            try SMAppService.mainApp.unregister()
                        }
                        return nil
                    } catch {
                        return error
                    }
                },
                setAutomaticUpdates: { [weak self] enabled in
                    guard let self, self.hasConfiguredUpdaterKey else { return }
                    self.updaterController?.updater.automaticallyChecksForUpdates = enabled
                }
            )
        }
        settingsWindowController?.present()
    }

    private func openAbout() {
        NSApp.activate(ignoringOtherApps: true)
        NSApp.orderFrontStandardAboutPanel(nil)
    }

    private func handleControllerError(_ error: Error) {
        if let settingsWindowController, settingsWindowController.window?.isVisible == true {
            settingsWindowController.syncFromState()
        }
        if case LidSleepClientError.requiresApproval = error {
            return
        }
        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = "Lar Awake"
        alert.informativeText = error.localizedDescription
        alert.runModal()
    }
}
