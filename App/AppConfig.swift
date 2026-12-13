import InvoicingKit
import Foundation

/// Where the app points. Release builds always use invoicing.grekko.de; Debug builds can be pointed at the local stub
/// (`bin/stub-server`) with `xcrun simctl spawn <udid> defaults write de.grekko.invoicing-ios baseURL http://localhost:<port>`.
enum AppConfig {
    static let base: URL = debugBase ?? URL(string: "https://invoicing.grekko.de")!
    static let access: URL = debugAccess ?? LinkPolicy.access
    static let api = NativeAPI(base: base)

    #if DEBUG
    static let environment = NativeAPI.Environment.sandbox
    #else
    static let environment = NativeAPI.Environment.production
    #endif

    static func destination(of url: URL) -> LinkPolicy.Destination {
        LinkPolicy.destination(of: url, base: base, access: access)
    }
}
