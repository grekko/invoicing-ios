import Foundation
import Testing
@testable import InvoicingKit

let base = URL(string: "https://invoicing.grekko.de")!

/// `docs/spec/payloads/<name>`, read from the repo so the tests, the stub server and `simctl push` share one file.
func payload(_ name: String) throws -> Data {
    let root = URL(filePath: #filePath).deletingLastPathComponent().appending(path: "../../../../docs/spec/payloads")
    return try Data(contentsOf: root.appending(path: name).standardizedFileURL)
}

func response(_ status: Int, url: URL = base, headers: [String: String] = [:]) -> HTTPURLResponse {
    HTTPURLResponse(url: url, statusCode: status, httpVersion: nil, headerFields: headers)!
}

@Suite struct LinkPolicyTests {
    func destination(_ string: String) -> LinkPolicy.Destination {
        LinkPolicy.destination(of: URL(string: string)!, base: base)
    }

    @Test func invoicingPagesOpenInTheApp() {  // AB-6
        #expect(destination("https://invoicing.grekko.de/") == .app)
        #expect(destination("https://invoicing.grekko.de/invoices/42") == .app)
        #expect(destination("https://invoicing.grekko.de/invoices/42/edit") == .app)
        #expect(destination("https://invoicing.grekko.de/invoices/42/email/new") == .app)
        #expect(destination("https://invoicing.grekko.de/invoices/pdf") == .app)
    }

    @Test func pdfAndMiteExportAreFiles() {  // DF-1
        #expect(destination("https://invoicing.grekko.de/invoices/42/pdf") == .file)
        #expect(destination("https://invoicing.grekko.de/invoices/42/mite_export") == .file)
        #expect(destination("https://invoicing.grekko.de/invoices/42/pdf?x=1") == .file)
        #expect(destination("https://invoicing.grekko.de/invoices/new/pdf") == .app)
    }

    @Test func signInPageStaysInTheApp() {  // AB-1
        #expect(destination("https://invoicing.grekko.de/session/new") == .app)
        #expect(destination("https://other.example/session/new") == .external)
    }

    @Test func otherSitesAreExternal() {  // AB-7
        #expect(destination("https://example.com/") == .external)
        #expect(destination("mailto:a@b.de") == .external)
        #expect(destination("http://invoicing.grekko.de/") == .external)
    }
}

@Suite struct NativeAPITests {
    let api = NativeAPI(base: base)

    @Test func registerDeviceBody() throws {  // AB-9
        let request = api.registerDevice(apnsToken: Data([0xAB, 0x01]), environment: .sandbox)
        #expect(request.url?.absoluteString == "https://invoicing.grekko.de/native/devices")
        #expect(request.httpMethod == "POST")
        #expect(request.value(forHTTPHeaderField: "Content-Type") == "application/json")
        #expect(String(data: try #require(request.httpBody), encoding: .utf8) == #"{"apns_token":"ab01","environment":"sandbox"}"#)
    }

    @Test func classify() {  // AB-11
        #expect(api.classify(response(204)) == .ok)
        #expect(api.classify(response(200, headers: ["Content-Type": "application/json"])) == .ok)
        #expect(api.classify(response(200, headers: ["Content-Type": "text/html"])) == .needsLogin)
        #expect(api.classify(response(302)) == .needsLogin)
        #expect(api.classify(response(401)) == .needsLogin)
        #expect(api.classify(response(403)) == .needsLogin)
        // A refusal is "needs login" whatever its content type (AB-11), even a JSON one.
        let json = ["Content-Type": "application/json"]
        #expect(api.classify(response(302, headers: json)) == .needsLogin)
        #expect(api.classify(response(401, headers: json)) == .needsLogin)
        #expect(api.classify(response(403, headers: json)) == .needsLogin)
        #expect(api.classify(response(204, url: URL(string: "https://other.example/x")!)) == .needsLogin)
        #expect(api.classify(response(422, headers: ["Content-Type": "application/json"])) == .failed(422))
        #expect(api.classify(nil) == .failed(nil))
    }

    @Test func classifyDownload() {  // DF-1 to DF-3
        #expect(api.classifyDownload(response(200, headers: ["Content-Type": "application/pdf"])) == .ok)
        #expect(api.classifyDownload(response(302, headers: ["Location": "/invoices/42"]))
            == .page(URL(string: "https://invoicing.grekko.de/invoices/42")!))
        #expect(api.classifyDownload(response(302, headers: ["Location": "https://other.example/login"]))
            == .needsLogin)
        // An expired session: Invoicing redirects to its own sign-in page; the reload meets it, not the download.
        #expect(api.classifyDownload(response(302, headers: ["Location": "/session/new"])) == .needsLogin)
        #expect(api.classifyDownload(response(302, headers: ["Location": "https://invoicing.grekko.de/session/new"])) == .needsLogin)
        #expect(api.classifyDownload(response(403)) == .needsLogin)
        #expect(api.classifyDownload(response(200, headers: ["Content-Type": "text/html"])) == .needsLogin)
        #expect(api.classifyDownload(response(401)) == .needsLogin)
        #expect(api.classifyDownload(response(500)) == .failed(500))
    }

    @Test func userAgent() {  // AB-12
        #expect(NativeAPI.userAgentPrefix(version: "1.0").hasPrefix("Rechnungen-App; app-version: 1.0;"))
    }
}

@Suite struct AnmeldungTests {
    @Test func signInPageOnlyOnInvoicing() {  // AB-2
        #expect(Anmeldung.isSignInPage(URL(string: "https://invoicing.grekko.de/session/new")!, base: base))
        #expect(!Anmeldung.isSignInPage(URL(string: "https://invoicing.grekko.de/")!, base: base))
        #expect(!Anmeldung.isSignInPage(URL(string: "https://evil.example/session/new")!, base: base))
    }
}

@Suite struct FileNameTests {
    let url = URL(string: "https://invoicing.grekko.de/invoices/42/pdf")!

    @Test func fromContentDisposition() {  // DF-1
        #expect(FileName.from(contentDisposition: #"inline; filename="RE-202612-02.pdf""#, url: url) == "RE-202612-02.pdf")
        #expect(FileName.from(contentDisposition: #"inline; filename="x.pdf"; filename*=UTF-8''Zeiterfassung-RE%E2%80%9101.pdf"#, url: url)
            == "Zeiterfassung-RE‑01.pdf")
        #expect(FileName.from(contentDisposition: #"inline; filename="../../etc""#, url: url) == "etc")
        #expect(FileName.from(contentDisposition: nil, url: url, mimeType: "application/pdf") == "pdf.pdf")
    }
}

@Suite struct DeviceRegistrationTests {
    let token = Data([1, 2, 3])

    @Test func asksOnceThenRegistersThenSends() {  // AB-9
        var state = DeviceRegistration()
        do { let r = state.signedInPageLoaded(authorizationStatus: .notDetermined); #expect(r == .askPermission) }
        do { let r = state.signedInPageLoaded(authorizationStatus: .notDetermined); #expect(r == .none) }
        do { let r = state.permissionFinished(granted: true); #expect(r) }
        do { let r = state.didReceiveAPNsToken(token); #expect(r == token) }
        do { let r = state.signedInPageLoaded(authorizationStatus: .authorized); #expect(r == .none) }  // in flight
        do { let r = state.sendFinished(token, ok: true); #expect(r == nil) }
        do { let r = state.signedInPageLoaded(authorizationStatus: .authorized); #expect(r == .none) }  // acknowledged
    }

    @Test func failedSendRetriesOnNextPage() {
        var state = DeviceRegistration()
        _ = state.signedInPageLoaded(authorizationStatus: .authorized)
        do { let r = state.didReceiveAPNsToken(token); #expect(r == token) }
        do { let r = state.sendFinished(token, ok: false); #expect(r == nil) }
        do { let r = state.signedInPageLoaded(authorizationStatus: .authorized); #expect(r == .send(token)) }
    }

    @Test func noTokenBeforeSignIn() {
        var state = DeviceRegistration()
        do { let r = state.didReceiveAPNsToken(token); #expect(r == nil) }
        do { let r = state.signedInPageLoaded(authorizationStatus: .authorized); #expect(r == .send(token)) }
    }

    /// A token that arrives before the sign-in: activation registers until it has arrived, then the token waits for a page.
    @Test func aTokenBeforeTheSignInWaitsForThePage() {
        var state = DeviceRegistration()
        do { let r = state.appBecameActive(authorizationStatus: .authorized); #expect(r == .registerForAPNs) }
        do { let r = state.appBecameActive(authorizationStatus: .authorized); #expect(r == .registerForAPNs) }  // none arrived yet
        do { let r = state.didReceiveAPNsToken(token); #expect(r == nil) }  // not signed in: waits for a page
        do { let r = state.appBecameActive(authorizationStatus: .authorized); #expect(r == .none) }
        do { let r = state.signedInPageLoaded(authorizationStatus: .authorized); #expect(r == .send(token)) }
    }

    @Test func activationNeverSendsAToken() {
        var state = DeviceRegistration()
        _ = state.signedInPageLoaded(authorizationStatus: .authorized)
        do { let r = state.didReceiveAPNsToken(token); #expect(r == token) }
        do { let r = state.sendFinished(token, ok: false); #expect(r == nil) }
        do { let r = state.appBecameActive(authorizationStatus: .authorized); #expect(r == .none) }  // retry waits for a page
        do { let r = state.signedInPageLoaded(authorizationStatus: .authorized); #expect(r == .send(token)) }
    }

    /// The late Allow after a signed-in page already asked (AB-9): the question was open, the app was reopened, the page
    /// asked again, and iOS answered that request with `granted: false`. No page loads after the Allow, so activation
    /// registers, also when the page's question has finished only after it (`finishedBeforeActivation` false).
    @Test(arguments: [true, false])
    func aLateAllowAfterASignedInPageAskedRegistersOnActivation(finishedBeforeActivation: Bool) {
        var state = DeviceRegistration()
        do { let r = state.appBecameActive(authorizationStatus: .notDetermined); #expect(r == .none) }  // a
        do { let r = state.signedInPageLoaded(authorizationStatus: .notDetermined); #expect(r == .askPermission) }  // b
        do { let r = state.appBecameActive(authorizationStatus: .notDetermined); #expect(r == .none) }
        if finishedBeforeActivation { do { let r = state.permissionFinished(granted: false); #expect(!r) } }
        do { let r = state.appBecameActive(authorizationStatus: .authorized); #expect(r == .registerForAPNs) }  // c
        if !finishedBeforeActivation { do { let r = state.permissionFinished(granted: false); #expect(!r) } }
        do { let r = state.didReceiveAPNsToken(token); #expect(r == token) }  // d: signed in, so at once
        do { let r = state.didReceiveAPNsToken(token); #expect(r == nil) }  // in flight
        do { let r = state.sendFinished(token, ok: true); #expect(r == nil) }
        do { let r = state.didReceiveAPNsToken(token); #expect(r == nil) }  // acknowledged
    }

    /// Every status with asking allowed (a signed-in page) and not allowed (launch, activation).
    @Test func eachStatusWithAskingAllowedAndNot() {
        for (status, mayAsk, expected) in [
            (DeviceRegistration.AuthorizationStatus.notDetermined, true, DeviceRegistration.Action.askPermission),
            (.notDetermined, false, .none),
            (.authorized, true, .registerForAPNs),
            (.authorized, false, .registerForAPNs),
            (.other, true, .none),
            (.other, false, .none),
        ] {
            var state = DeviceRegistration()
            let r = mayAsk ? state.signedInPageLoaded(authorizationStatus: status) : state.appBecameActive(authorizationStatus: status)
            #expect(r == expected, "\(status) asking \(mayAsk)")
        }
    }
}

@Suite struct PushTargetTests {
    func userInfo(_ name: String) throws -> [AnyHashable: Any] {
        try JSONSerialization.jsonObject(with: payload(name)) as! [AnyHashable: Any]
    }

    @Test func payloadsOpenTheirPath() throws {  // AM-1
        #expect(PushTarget(userInfo: try userInfo("overdue.apns")) == .page("/invoices/45"))
        #expect(PushTarget(userInfo: try userInfo("digest.apns")) == .page("/"))
        #expect(PushTarget.page("/invoices/45").url(base: base).absoluteString == "https://invoicing.grekko.de/invoices/45")
    }

    @Test func anythingElseOpensTheDashboard() {  // AM-2
        for path in [nil, "", "invoices/1", "//evil.example/x", "https://evil.example/", "/a b", "/a\\b", "/a\nb"] as [String?] {
            #expect(PushTarget(userInfo: ["path": path as Any]) == .dashboard, "\(String(describing: path))")
        }
        #expect(PushTarget.dashboard.url(base: base).absoluteString == "https://invoicing.grekko.de/")
    }

    /// `waiting` (NT-13): held and not routed yet, so no tab preloads; routed or opened, it no longer waits.
    @Test func aHeldTargetWaitsUntilRouted() {
        let base = URL(string: "https://invoicing.grekko.de/")!
        let target = URL(string: "https://invoicing.grekko.de/invoices/45")!
        var held = HeldTarget()
        #expect(!held.waiting)
        held.hold(target)
        #expect(held.waiting)
        held.routed()
        #expect(!held.waiting)
        do { let r = held.pageLoaded(target); #expect(r == nil) }  // routed, its page loaded: cleared
        #expect(!held.waiting)
        held.hold(target)
        do { let r = held.pageLoaded(base); #expect(r == target) }  // another page loaded: it opens
        #expect(!held.waiting)
    }

    @Test func heldTargetNewestWinsAndOpensOnce() {  // AM-3
        var held = HeldTarget()
        let a = URL(string: "https://invoicing.grekko.de/invoices/1")!
        let b = URL(string: "https://invoicing.grekko.de/invoices/2")!
        held.hold(a)
        held.hold(b)
        do { let r = held.pageLoaded(base); #expect(r == b) }
        do { let r = held.pageLoaded(base); #expect(r == nil) }
        held.hold(a)
        held.routed()
        do { let r = held.pageLoaded(base); #expect(r == nil) }
        do { let r = held.pageLoaded(a); #expect(r == nil) }
        #expect(held.url == nil)
    }

    @Test func heldTargetRedirectedStillOpensOnce() {  // AM-3: the routed target lands elsewhere (a redirect)
        var held = HeldTarget()
        let target = URL(string: "https://invoicing.grekko.de/invoices/999")!
        let landed = URL(string: "https://invoicing.grekko.de/invoices")!
        held.hold(target)
        held.routed()
        do { let r = held.pageLoaded(landed); #expect(r == nil) }
        #expect(held.url == nil)
        do { let r = held.pageLoaded(base); #expect(r == nil) }
    }

    @Test func widgetAccessLink() {  // WA-1
        #expect(AppLink.isWidgetAccess(URL(string: "invoicing-ios://widget-access")!))
        #expect(!AppLink.isWidgetAccess(URL(string: "invoicing-ios://other")!))
        #expect(!AppLink.isWidgetAccess(URL(string: "https://widget-access")!))
    }
}

@Suite struct PreviewFileStoreTests {  // DF-4
    let fm = FileManager.default

    func scratch() throws -> (PreviewFileStore, URL) {
        let dir = fm.temporaryDirectory.appending(path: "PreviewFileStoreTests-\(UUID().uuidString)", directoryHint: .isDirectory)
        try fm.createDirectory(at: dir, withIntermediateDirectories: true)
        return (PreviewFileStore(root: dir.appending(path: "FilePreview", directoryHint: .isDirectory)), dir)
    }

    func download(in dir: URL) throws -> URL {
        let file = dir.appending(path: "download-\(UUID().uuidString)")
        try Data("%PDF".utf8).write(to: file)
        return file
    }

    @Test func stageMovesIntoAFreshSubfolder() throws {
        let (store, dir) = try scratch()
        defer { try? fm.removeItem(at: dir) }
        let first = try store.stage(downloaded: try download(in: dir), name: "RE-1.pdf")
        let second = try store.stage(downloaded: try download(in: dir), name: "RE-1.pdf")
        #expect(first.lastPathComponent == "RE-1.pdf")
        #expect(first.deletingLastPathComponent().deletingLastPathComponent().standardizedFileURL == store.root.standardizedFileURL)
        #expect(first.deletingLastPathComponent() != second.deletingLastPathComponent())
        #expect(fm.fileExists(atPath: first.path) && fm.fileExists(atPath: second.path))
    }

    @Test func failedStageLeavesNothing() throws {
        let (store, dir) = try scratch()
        defer { try? fm.removeItem(at: dir) }
        let downloaded = try download(in: dir)
        #expect(throws: (any Error).self) { try store.stage(downloaded: downloaded, name: "a/b/c.pdf") }  // no such folder
        #expect(!fm.fileExists(atPath: downloaded.path))
        #expect(((try? fm.contentsOfDirectory(atPath: store.root.path)) ?? []).isEmpty)
    }

    @Test func removeDropsTheStagedFolderOnlyUnderRoot() throws {
        let (store, dir) = try scratch()
        defer { try? fm.removeItem(at: dir) }
        let staged = try store.stage(downloaded: try download(in: dir), name: "RE-1.pdf")
        store.remove(staged)
        #expect(!fm.fileExists(atPath: staged.deletingLastPathComponent().path))
        store.remove(staged)  // idempotent
        let outside = try download(in: dir)
        store.remove(outside)  // its folder is not under root: left alone
        #expect(fm.fileExists(atPath: outside.path))
    }

    @Test func cleanAllWipesRoot() throws {
        let (store, dir) = try scratch()
        defer { try? fm.removeItem(at: dir) }
        _ = try store.stage(downloaded: try download(in: dir), name: "RE-1.pdf")
        store.cleanAll()
        #expect(!fm.fileExists(atPath: store.root.path))
    }
}
