import InvoicingKit
import UIKit
import UserNotifications

/// Asks for notification permission after the Anmeldung and keeps Invoicing's copy of this device's Geräte-Token
/// current (spec AB-9). A registration that couldn't be sent waits for the next signed-in page load.
@MainActor
final class Registrar {
    static let shared = Registrar()

    private var state = DeviceRegistration()
    private var keyboardIsClosing = false
    private var keyboardClosed: CheckedContinuation<Void, Never>?

    /// Called from launch, or the closing after the Sign in is missed. iOS stops a closing keyboard when the permission
    /// question comes, and on an iPhone Duo its bar then stays over the tab bar and the last tab stops answering. The
    /// first signed-in page renders only about 40 to 80 ms after the keyboard has closed, so nothing else keeps the order.
    /// Only a closing keyboard is waited for (`keyboardWillHide` seen, `keyboardDidHide` not yet): with none, the question
    /// comes at once. Not "a keyboard is up": iOS posts an extra `keyboardDidHide` before the real closing.
    func watchKeyboard() {
        for (name, closing) in [(UIResponder.keyboardWillHideNotification, true), (UIResponder.keyboardDidHideNotification, false),
                                (UIResponder.keyboardWillShowNotification, false)] {
            NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { _ in
                MainActor.assumeIsolated {
                    self.keyboardIsClosing = closing
                    guard !closing else { return }
                    self.keyboardClosed?.resume()
                    self.keyboardClosed = nil
                }
            }
        }
    }

    /// Launch, and the scene becoming active, which iOS does when the permission alert closes: an "Allow" tapped after the
    /// app was reopened ends here, with no page loading after it. Registers with APNs when allowed and no Geräte-Token has
    /// arrived in this launch; never asks and never sends (`DeviceRegistration.appBecameActive`).
    func appBecameActive() {
        Task {
            let status = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus.registrationStatus
            guard state.appBecameActive(authorizationStatus: status) == .registerForAPNs else { return }
            log.info("Allowed, no APNs token yet: registering")
            UIApplication.shared.registerForRemoteNotifications()
        }
    }

    /// An Invoicing page loaded, so the cookies are fresh: ask for permission while undecided, register with APNs
    /// until a Geräte-Token arrives, or resend what failed.
    func signedInPageLoaded() {
        Task {
            let center = UNUserNotificationCenter.current()
            let status = await center.notificationSettings().authorizationStatus.registrationStatus
            switch state.signedInPageLoaded(authorizationStatus: status) {
            case .none:
                break
            case .askPermission:
                // One wait at a time: `state` returns `.askPermission` again only after `permissionFinished`.
                if keyboardIsClosing { await withCheckedContinuation { keyboardClosed = $0 } }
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
