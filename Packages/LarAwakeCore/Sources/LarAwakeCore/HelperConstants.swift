import Foundation

public enum HelperConstants {
    public static let appBundleIdentifier = "works.lar.awake"
    public static let machServiceName = "works.lar.awake.helper"
    public static let daemonPlistName = "works.lar.awake.helper.plist"

    /// Builds a macOS code signing requirement matching the main Lar Awake app
    /// signed by the given 10-character Apple Team ID.
    public static func codeSigningRequirement(teamIdentifier: String) -> String? {
        guard teamIdentifier.count == 10,
              teamIdentifier.allSatisfy({ $0.isASCII && ($0.isUppercase || $0.isNumber) }) else {
            return nil
        }
        return #"anchor apple generic and identifier "\#(appBundleIdentifier)" and certificate leaf[subject.OU] = "\#(teamIdentifier)""#
    }
}

@objc(LarAwakeSleepHelperProtocol)
public protocol SleepHelperProtocol {
    func setSleepDisabled(_ disabled: Bool, withReply reply: @escaping (Bool, String?) -> Void)
    func ping(withReply reply: @escaping (Bool) -> Void)
}
