import Foundation

/// Coordinates notification permission, APNs registration and one `POST /native/devices` at a time for the
/// Geräte-Token (spec AB-9).
public struct DeviceRegistration: Equatable, Sendable {
    public enum AuthorizationStatus: Equatable, Sendable {
        case notDetermined
        case authorized
        case other
    }

    public enum Action: Equatable, Sendable {
        case none
        case askPermission
        case registerForAPNs
        case send(Data)
    }

    private var apnsToken: Data?
    private var signedIn = false
    private var askingPermission = false
    private var inFlight = false
    private var acknowledged: Data?

    public init() {}

    /// An Invoicing page rendered with valid cookies. Asks for permission while undecided, registers with APNs while
    /// authorized without a Geräte-Token (iOS may answer neither callback while offline), or sends a token Invoicing
    /// hasn't acknowledged in this launch when no request is in flight.
    public mutating func signedInPageLoaded(authorizationStatus: AuthorizationStatus) -> Action {
        signedIn = true
        switch authorizationStatus {
        case .notDetermined:
            guard !askingPermission else { return .none }
            askingPermission = true
            return .askPermission
        case .authorized where apnsToken == nil:
            return .registerForAPNs
        case .authorized, .other:
            return beginSendIfNeeded().map(Action.send) ?? .none
        }
    }

    /// The permission prompt finished. True when the caller should register for remote notifications.
    public mutating func permissionFinished(granted: Bool) -> Bool {
        askingPermission = false
        return granted && apnsToken == nil
    }

    /// APNs delivered a Geräte-Token. Returns it to send now if signed in, idle and not yet acknowledged.
    public mutating func didReceiveAPNsToken(_ token: Data) -> Data? {
        apnsToken = token
        return beginSendIfNeeded()
    }

    /// A `POST /native/devices` finished. On success records the token and returns a newer one to send at once if it
    /// changed in flight; on failure waits for the next signed-in page load.
    public mutating func sendFinished(_ token: Data, ok: Bool) -> Data? {
        inFlight = false
        guard ok else { return nil }
        acknowledged = token
        return beginSendIfNeeded()
    }

    private mutating func beginSendIfNeeded() -> Data? {
        guard signedIn, !inFlight, let apnsToken, apnsToken != acknowledged else { return nil }
        inFlight = true
        return apnsToken
    }
}
