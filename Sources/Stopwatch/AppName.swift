import Foundation

extension Bundle {
    // The test runner and a bare SwiftPM executable can run without an app bundle.
    var appName: String {
        object(forInfoDictionaryKey: "CFBundleDisplayName") as? String
            ?? ProcessInfo.processInfo.processName
    }
}
