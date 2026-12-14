import Foundation
import Security

/// The Rechnungs-Widget's tokens (spec widget-access.md): the bearer token for `/api/v1/widget` and the iPhone's own
/// Cloudflare Access service token, kept in the Keychain group the app and the widget extension share.
public struct WidgetTokens: Equatable, Sendable {
    public var apiToken: String?
    public var clientID: String?
    public var clientSecret: String?

    public init(apiToken: String? = nil, clientID: String? = nil, clientSecret: String? = nil) {
        self.apiToken = apiToken
        self.clientID = clientID
        self.clientSecret = clientSecret
    }

    /// Both halves of the service token, or nothing to send.
    public var serviceToken: (id: String, secret: String)? {
        guard let clientID, let clientSecret, !clientID.isEmpty, !clientSecret.isEmpty else { return nil }
        return (clientID, clientSecret)
    }
}

public enum WidgetAccess {
    /// What the clipboard held: one line is the bearer token alone; three lines are bearer token, Client ID, Client
    /// Secret. Anything else is nothing (WA-2 to WA-4).
    public enum Paste: Equatable, Sendable {
        case apiToken(String)
        case all(apiToken: String, clientID: String, clientSecret: String)
    }

    /// Lines trimmed, empty ones dropped.
    public static func parse(_ text: String?) -> Paste? {
        let lines = (text ?? "").split(whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        switch lines.count {
        case 1: return .apiToken(lines[0])
        case 3: return .all(apiToken: lines[0], clientID: lines[1], clientSecret: lines[2])
        default: return nil
        }
    }

    /// The Keychain items one paste writes: only the bearer token for one line, so the stored service token stays.
    public static func items(_ paste: Paste) -> [(Keychain.Account, String)] {
        switch paste {
        case .apiToken(let token): [(.apiToken, token)]
        case let .all(token, id, secret): [(.apiToken, token), (.clientID, id), (.clientSecret, secret)]
        }
    }
}

/// The Keychain queries of spec widget-access.md, decision 1. The app and the extension pass the access group with
/// their team prefix (`$(AppIdentifierPrefix)de.grekko.invoicing-ios.shared`, from their entitlements).
public struct Keychain: Sendable {
    public enum Account: String, Sendable, CaseIterable {
        case apiToken = "api-token"
        case clientID = "cf-access-client-id"
        case clientSecret = "cf-access-client-secret"
    }

    public static let service = "de.grekko.invoicing-ios.widget"
    public let accessGroup: String

    public init(accessGroup: String) { self.accessGroup = accessGroup }

    func base(_ account: Account) -> [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: Self.service,
         kSecAttrAccount as String: account.rawValue,
         kSecAttrAccessGroup as String: accessGroup,
         kSecUseDataProtectionKeychain as String: true]
    }

    /// For `SecItemCopyMatching`.
    public func readQuery(_ account: Account) -> [String: Any] {
        base(account).merging([kSecReturnData as String: true, kSecMatchLimit as String: kSecMatchLimitOne]) { $1 }
    }

    /// For `SecItemUpdate`, with `base` as the query: the value and its accessibility (WA-5).
    public func updateAttributes(_ value: String) -> [String: Any] {
        [kSecValueData as String: Data(value.utf8),
         kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly]
    }

    /// For `SecItemAdd`, when the update found no item.
    public func addQuery(_ account: Account, _ value: String) -> [String: Any] {
        base(account).merging(updateAttributes(value)) { $1 }
    }

    /// Writes `value` (update, else add). Returns the `OSStatus` of the last call.
    @discardableResult
    public func write(_ account: Account, _ value: String) -> OSStatus {
        let status = SecItemUpdate(base(account) as CFDictionary, updateAttributes(value) as CFDictionary)
        guard status == errSecItemNotFound else { return status }
        return SecItemAdd(addQuery(account, value) as CFDictionary, nil)
    }

    public func read(_ account: Account) -> String? {
        var result: AnyObject?
        guard SecItemCopyMatching(readQuery(account) as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    public func tokens() -> WidgetTokens {
        WidgetTokens(apiToken: read(.apiToken), clientID: read(.clientID), clientSecret: read(.clientSecret))
    }
}
