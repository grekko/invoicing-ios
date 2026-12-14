import InvoicingKit
import UIKit
import UserNotifications

/// Asks for notification permission after the Anmeldung and keeps Invoicing's copy of this device's Geräte-Token
/// current (spec AB-9). A registration that couldn't be sent waits for the next signed-in page load.
@MainActor
final class Registrar {
    static let shared = Registrar()

    private var state = DeviceRegistration()

    /// An Invoicing page loaded, so the cookies are fresh: ask for permission while undecided, register with APNs
    /// until a Geräte-Token arrives, or resend what failed.
    func signedInPageLoaded() {
        Task {
            await NativeClient.keepAccessCookie()
            let center = UNUserNotificationCenter.current()
            let status = await center.notificationSettings().authorizationStatus.registrationStatus
            switch state.signedInPageLoaded(authorizationStatus: status) {
            case .none:
                break
            case .askPermission:
                let granted = (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
                if state.permissionFinished(granted: granted) {
                    UIApplication.shared.registerForRemoteNotifications()
                }
            case .registerForAPNs:
                UIApplication.shared.registerForRemoteNotifications()
            case .send(let token):
                await send(token)
            }
        }
    }

    func didRegister(apnsToken token: Data) {
        guard let token = state.didReceiveAPNsToken(token) else { return }
        Task { await send(token) }
    }

    private func send(_ initial: Data) async {
        var next: Data? = initial
        while let token = next {
            let ok = await NativeClient.send(AppConfig.api.registerDevice(apnsToken: token, environment: AppConfig.environment)) == .ok
            next = state.sendFinished(token, ok: ok)
        }
    }
}

private extension UNAuthorizationStatus {
    var registrationStatus: DeviceRegistration.AuthorizationStatus {
        switch self {
        case .notDetermined: .notDetermined
        case .authorized: .authorized
        default: .other
        }
    }
}
