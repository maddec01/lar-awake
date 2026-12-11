import Foundation
import LarAwakeCore
import Security

final class SleepHelperService: NSObject, NSXPCListenerDelegate, SleepHelperProtocol {
    private let queue = DispatchQueue(label: "works.lar.awake.helper.state")
    private var activeConnections = 0
    private var idleExitWorkItem: DispatchWorkItem?
    private var sleepDisabled = false

    func clearSleepDisabledOnStartup() {
        queue.sync {
            _ = runPMSet(disabled: false)
            sleepDisabled = false
            scheduleIdleExit(after: 5)
        }
    }

    func shutdown() {
        queue.sync {
            idleExitWorkItem?.cancel()
            idleExitWorkItem = nil
            if sleepDisabled {
                _ = runPMSet(disabled: false)
                sleepDisabled = false
            }
        }
    }

    // MARK: - NSXPCListenerDelegate

    func listener(_ listener: NSXPCListener, shouldAcceptNewConnection newConnection: NSXPCConnection) -> Bool {
        newConnection.exportedInterface = NSXPCInterface(with: SleepHelperProtocol.self)
        newConnection.exportedObject = self

        queue.sync {
            activeConnections += 1
            idleExitWorkItem?.cancel()
            idleExitWorkItem = nil
        }

        newConnection.invalidationHandler = { [weak self] in
            self?.handleConnectionClosed()
        }

        newConnection.resume()
        return true
    }

    // MARK: - SleepHelperProtocol

    func setSleepDisabled(_ disabled: Bool, withReply reply: @escaping (Bool, String?) -> Void) {
        queue.async { [weak self] in
            guard let self else {
                reply(false, "Helper unavailable.")
                return
            }
            let result = self.runPMSet(disabled: disabled)
            if result.success {
                self.sleepDisabled = disabled
            }
            reply(result.success, result.error)
        }
    }

    func ping(withReply reply: @escaping (Bool) -> Void) {
        reply(true)
    }

    // MARK: - Internal

    private func handleConnectionClosed() {
        queue.async { [weak self] in
            guard let self else { return }
            self.activeConnections = max(0, self.activeConnections - 1)
            if self.activeConnections == 0 {
                if self.sleepDisabled {
                    _ = self.runPMSet(disabled: false)
                    self.sleepDisabled = false
                }
                self.scheduleIdleExit(after: 1)
            }
        }
    }

    private func scheduleIdleExit(after seconds: TimeInterval) {
        idleExitWorkItem?.cancel()
        let item = DispatchWorkItem { [weak self] in
            guard let self, self.activeConnections == 0 else { return }
            if self.sleepDisabled {
                _ = self.runPMSet(disabled: false)
                self.sleepDisabled = false
            }
            exit(0)
        }
        idleExitWorkItem = item
        queue.asyncAfter(deadline: .now() + seconds, execute: item)
    }

    private func runPMSet(disabled: Bool) -> (success: Bool, error: String?) {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/pmset")
        process.arguments = ["disablesleep", disabled ? "1" : "0"]

        let stderrPipe = Pipe()
        process.standardOutput = FileHandle.nullDevice
        process.standardError = stderrPipe

        do {
            try process.run()
            process.waitUntilExit()
            if process.terminationStatus == 0 {
                return (true, nil)
            }
            let data = stderrPipe.fileHandleForReading.readDataToEndOfFile()
            let message = String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines)
            return (false, message?.isEmpty == false ? message : "pmset exited with status \(process.terminationStatus).")
        } catch {
            return (false, error.localizedDescription)
        }
    }
}

private func currentTeamIdentifier() -> String? {
    var selfCode: SecCode?
    guard SecCodeCopySelf([], &selfCode) == errSecSuccess, let selfCode else {
        return nil
    }
    var staticCode: SecStaticCode?
    guard SecCodeCopyStaticCode(selfCode, [], &staticCode) == errSecSuccess, let staticCode else {
        return nil
    }
    var infoCF: CFDictionary?
    let flags = SecCSFlags(rawValue: kSecCSSigningInformation)
    guard SecCodeCopySigningInformation(staticCode, flags, &infoCF) == errSecSuccess,
          let info = infoCF as? [String: Any],
          let teamID = info[kSecCodeInfoTeamIdentifier as String] as? String else {
        return nil
    }
    return teamID
}

signal(SIGPIPE, SIG_IGN)

guard let teamID = currentTeamIdentifier(),
      let requirement = HelperConstants.codeSigningRequirement(teamIdentifier: teamID) else {
    fputs("works.lar.awake.helper: refusing to start without a valid Apple code signing Team ID.\n", stderr)
    exit(1)
}

let service = SleepHelperService()
service.clearSleepDisabledOnStartup()

let termSource = DispatchSource.makeSignalSource(signal: SIGTERM, queue: .main)
signal(SIGTERM, SIG_IGN)
termSource.setEventHandler {
    service.shutdown()
    exit(0)
}
termSource.resume()

let intSource = DispatchSource.makeSignalSource(signal: SIGINT, queue: .main)
signal(SIGINT, SIG_IGN)
intSource.setEventHandler {
    service.shutdown()
    exit(0)
}
intSource.resume()

let listener = NSXPCListener(machServiceName: HelperConstants.machServiceName)
listener.delegate = service
listener.setConnectionCodeSigningRequirement(requirement)
listener.resume()

dispatchMain()
