import Foundation
import LarAwakeCore
import ServiceManagement

enum LidSleepClientError: LocalizedError {
    case requiresApproval
    case registrationFailed(String)
    case helperFailed(String)

    var errorDescription: String? {
        switch self {
        case .requiresApproval:
            return "Approve the Lar Awake helper in System Settings → General → Login Items & Extensions to keep awake with the lid closed."
        case let .registrationFailed(message):
            return "Could not register the lid-closed helper: \(message)"
        case let .helperFailed(message):
            return "Lid-closed helper error: \(message)"
        }
    }
}

final class XPCLidSleepClient: LidSleepManaging {
    private let service = SMAppService.daemon(plistName: HelperConstants.daemonPlistName)
    private var connection: NSXPCConnection?

    var status: SMAppService.Status {
        service.status
    }

    func registerHelperIfNeeded() -> Result<SMAppService.Status, Error> {
        switch service.status {
        case .enabled:
            return .success(.enabled)
        case .requiresApproval:
            return .success(.requiresApproval)
        case .notRegistered, .notFound:
            do {
                try service.register()
                return .success(service.status)
            } catch {
                if service.status == .requiresApproval {
                    return .success(.requiresApproval)
                }
                return .failure(LidSleepClientError.registrationFailed(error.localizedDescription))
            }
        @unknown default:
            return .success(service.status)
        }
    }

    func openSystemSettings() {
        SMAppService.openSystemSettingsLoginItems()
    }

    func setSleepDisabled(_ disabled: Bool, completion: @escaping (Result<Void, Error>) -> Void) {
        if disabled {
            switch registerHelperIfNeeded() {
            case .success(.enabled):
                break
            case .success(.requiresApproval):
                DispatchQueue.main.async { completion(.failure(LidSleepClientError.requiresApproval)) }
                return
            case .success:
                DispatchQueue.main.async { completion(.failure(LidSleepClientError.requiresApproval)) }
                return
            case let .failure(error):
                DispatchQueue.main.async { completion(.failure(error)) }
                return
            }
        } else if connection == nil && service.status != .enabled {
            DispatchQueue.main.async { completion(.success(())) }
            return
        }

        let conn = activeConnection()
        let proxy = conn.remoteObjectProxyWithErrorHandler { [weak self] error in
            if !disabled {
                self?.closeConnection()
            }
            DispatchQueue.main.async {
                completion(.failure(LidSleepClientError.helperFailed(error.localizedDescription)))
            }
        } as? SleepHelperProtocol

        guard let proxy else {
            closeConnection()
            DispatchQueue.main.async {
                completion(.failure(LidSleepClientError.helperFailed("XPC proxy unavailable.")))
            }
            return
        }

        proxy.setSleepDisabled(disabled) { [weak self] success, message in
            if !disabled || !success {
                self?.closeConnection()
            }
            DispatchQueue.main.async {
                if success {
                    completion(.success(()))
                } else {
                    completion(.failure(LidSleepClientError.helperFailed(message ?? "Unknown error.")))
                }
            }
        }
    }

    func clearSleepDisabledSynchronously() {
        guard let conn = connection else { return }
        let proxy = conn.synchronousRemoteObjectProxyWithErrorHandler { _ in } as? SleepHelperProtocol
        proxy?.setSleepDisabled(false) { _, _ in }
        closeConnection()
    }

    private func activeConnection() -> NSXPCConnection {
        if let connection {
            return connection
        }
        let conn = NSXPCConnection(machServiceName: HelperConstants.machServiceName, options: .privileged)
        conn.remoteObjectInterface = NSXPCInterface(with: SleepHelperProtocol.self)
        conn.invalidationHandler = { [weak self] in
            DispatchQueue.main.async {
                if self?.connection === conn {
                    self?.connection = nil
                }
            }
        }
        conn.resume()
        connection = conn
        return conn
    }

    private func closeConnection() {
        connection?.invalidate()
        connection = nil
    }
}
