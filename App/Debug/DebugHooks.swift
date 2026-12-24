#if DEBUG
import Foundation
import InvoicingKit

// Debug-only (excluded from Release by EXCLUDED_SOURCE_FILE_NAMES "Debug*.swift"). Read from UserDefaults, so
// `defaults write` survives a launch from a notification, which drops launch arguments.
extension AppConfig {
    /// `baseURL http://127.0.0.1:<port>`: the stub server instead of invoicing.grekko.de (spec AB-13).
    static var debugBase: URL? { UserDefaults.standard.string(forKey: "baseURL").flatMap(URL.init(string:)) }
}

/// The simulator can't be relied on to tap a banner in time, so a check opens an App-Mitteilung's target the way a tap
/// does: `xcrun simctl spawn <udid> defaults write de.grekko.invoicing-ios debugOpenPath /invoices/45`, then
/// `xcrun simctl spawn <udid> notifyutil -p de.grekko.invoicing-ios.debug-open`.
enum DebugOpen {
    static func observe() {
        // The Release gate's sentinel (bin/release-gate-list.txt): an archive is stripped, so this text guards it.
        log.notice("Debug hooks active: baseURL and debug-open")
        CFNotificationCenterAddObserver(CFNotificationCenterGetDarwinNotifyCenter(), nil, { _, _, _, _, _ in
            Task { @MainActor in
                let path = UserDefaults.standard.string(forKey: "debugOpenPath")
                AppRouter.shared.open(PushTarget(userInfo: ["path": path as Any]))
            }
        }, "de.grekko.invoicing-ios.debug-open" as CFString, nil, .deliverImmediately)
    }
}
#endif
