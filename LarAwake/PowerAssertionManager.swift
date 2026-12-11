import Foundation
import IOKit.pwr_mgt
import LarAwakeCore

enum PowerAssertionError: LocalizedError {
    case createFailed(type: String, code: IOReturn)

    var errorDescription: String? {
        switch self {
        case let .createFailed(type, code):
            return "Could not create power assertion \(type) (IOReturn \(code))."
        }
    }
}

final class IOKitPowerAssertionManager: PowerAssertionManaging {
    private let reason: CFString = "Lar Awake is keeping your Mac awake" as CFString
    private var systemSleepAssertionID: IOPMAssertionID?
    private var displaySleepAssertionID: IOPMAssertionID?

    var isHoldingAssertions: Bool {
        systemSleepAssertionID != nil || displaySleepAssertionID != nil
    }

    deinit {
        release()
    }

    func acquire() throws {
        if systemSleepAssertionID == nil {
            var id: IOPMAssertionID = 0
            let status = IOPMAssertionCreateWithName(
                kIOPMAssertionTypePreventUserIdleSystemSleep as CFString,
                IOPMAssertionLevel(kIOPMAssertionLevelOn),
                reason,
                &id
            )
            guard status == kIOReturnSuccess else {
                throw PowerAssertionError.createFailed(type: "PreventUserIdleSystemSleep", code: status)
            }
            systemSleepAssertionID = id
        }

        if displaySleepAssertionID == nil {
            var id: IOPMAssertionID = 0
            let status = IOPMAssertionCreateWithName(
                kIOPMAssertionTypePreventUserIdleDisplaySleep as CFString,
                IOPMAssertionLevel(kIOPMAssertionLevelOn),
                reason,
                &id
            )
            guard status == kIOReturnSuccess else {
                release()
                throw PowerAssertionError.createFailed(type: "PreventUserIdleDisplaySleep", code: status)
            }
            displaySleepAssertionID = id
        }
    }

    func release() {
        if let id = displaySleepAssertionID {
            IOPMAssertionRelease(id)
            displaySleepAssertionID = nil
        }
        if let id = systemSleepAssertionID {
            IOPMAssertionRelease(id)
            systemSleepAssertionID = nil
        }
    }
}
