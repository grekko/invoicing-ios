import Foundation
import Security

public enum WidgetAccess {
    /// What the clipboard held: exactly one non-empty line is the bearer token; anything else is nothing (WA-2, WA-3).
    public static func parse(_ text: String?) -> String? {
        let lines = (text ?? "").split(whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        return lines.count == 1 ? lines[0] : nil
    }
}

/// The Keychain queries of spec widget-access.md, decision 1. The app and the extension pass the access group with
/// their team prefix (`$(AppIdentifierPrefix)de.grekko.invoicing-ios.shared`, from their entitlements).
public struct Keychain: Sendable {
    public enum Account: String, Sendable, CaseIterable {
        case apiToken = "api-token"
    }

    /// The Cloudflare service token items of builds before 2026-12-14, deleted at launch (`removeLegacyItems`).
    public static let legacyAccounts = ["cf-access-client-id", "cf-access-client-secret"]

    public static let service = "de.grekko.invoicing-ios.widget"
    public let accessGroup: String

    public init(accessGroup: String) { self.accessGroup = accessGroup }

    func base(_ account: Account) -> [String: Any] { deleteQuery(account.rawValue) }

    func deleteQuery(_ account: String) -> [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: Self.service,
         kSecAttrAccount as String: account,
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

    public var apiToken: String? { read(.apiToken) }

    public func removeLegacyItems() {
        for account in Self.legacyAccounts { SecItemDelete(deleteQuery(account) as CFDictionary) }
    }
}
