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

    @Test func accessLoginStaysInTheApp() {  // AB-1
        #expect(destination("https://grekko.cloudflareaccess.com/cdn-cgi/access/login") == .accessLogin)
        #expect(destination("https://invoicing.grekko.de/cdn-cgi/access/authorized") == .accessLogin)
        #expect(destination("https://portainer.grekko.de/cdn-cgi/access/authorized") == .accessLogin)
        #expect(destination("http://portainer.grekko.de/cdn-cgi/access/authorized") == .external)
    }

    @Test func otherSitesAreExternal() {  // AB-7
        #expect(destination("https://grekko.mite.de/") == .external)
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
        #expect(api.classify(response(204, url: URL(string: "https://grekko.cloudflareaccess.com/x")!)) == .needsLogin)
        #expect(api.classify(response(422, headers: ["Content-Type": "application/json"])) == .failed(422))
        #expect(api.classify(nil) == .failed(nil))
    }

    @Test func classifyDownload() {  // DF-1 to DF-3
        #expect(api.classifyDownload(response(200, headers: ["Content-Type": "application/pdf"])) == .ok)
        #expect(api.classifyDownload(response(302, headers: ["Location": "/invoices/42"]))
            == .page(URL(string: "https://invoicing.grekko.de/invoices/42")!))
        #expect(api.classifyDownload(response(302, headers: ["Location": "https://grekko.cloudflareaccess.com/cdn-cgi/access/login"]))
            == .needsLogin)
        #expect(api.classifyDownload(response(200, headers: ["Content-Type": "text/html"])) == .needsLogin)
        #expect(api.classifyDownload(response(401)) == .needsLogin)
        #expect(api.classifyDownload(response(500)) == .failed(500))
    }

    @Test func userAgent() {  // AB-12
        #expect(NativeAPI.userAgentPrefix(version: "1.0") == "Rechnungen-App; app-version: 1.0;")
    }
}

@Suite struct AnmeldungTests {
    @Test func basicChallengeOnlyForInvoicing() {  // AB-5
        #expect(Anmeldung.isBasicChallenge(host: "invoicing.grekko.de", method: NSURLAuthenticationMethodHTTPBasic, base: base))
        #expect(!Anmeldung.isBasicChallenge(host: "evil.example", method: NSURLAuthenticationMethodHTTPBasic, base: base))
        #expect(!Anmeldung.isBasicChallenge(host: "invoicing.grekko.de", method: NSURLAuthenticationMethodServerTrust, base: base))
    }

    @Test func jwtExpiry() {  // AB-4
        let claims = Data(#"{"exp":1800000000}"#.utf8).base64EncodedString().replacingOccurrences(of: "=", with: "")
        #expect(Anmeldung.jwtExpiry("h.\(claims).s") == Date(timeIntervalSince1970: 1_800_000_000))
        #expect(Anmeldung.jwtExpiry("not-a-jwt") == nil)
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

    @Test func deniedNeverAsksAgain() {
        var state = DeviceRegistration()
        do { let r = state.signedInPageLoaded(authorizationStatus: .other); #expect(r == .none) }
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

    @Test func heldTargetNewestWinsAndOpensOnce() {  // AM-3
        var held = HeldTarget()
        let a = URL(string: "https://invoicing.grekko.de/invoices/1")!
        let b = URL(string: "https://invoicing.grekko.de/invoices/2")!
        held.hold(a)
        held.hold(b)
        do { let r = held.pageLoaded(base, sheetUp: true); #expect(r == nil) }
        do { let r = held.pageLoaded(base, sheetUp: false); #expect(r == b) }
        do { let r = held.pageLoaded(base, sheetUp: false); #expect(r == nil) }
        held.hold(a)
        held.routed()
        do { let r = held.pageLoaded(base, sheetUp: false); #expect(r == nil) }
        do { let r = held.pageLoaded(a, sheetUp: false); #expect(r == nil) }
        #expect(held.url == nil)
    }

    @Test func widgetAccessLink() {  // WA-1
        #expect(AppLink.isWidgetAccess(URL(string: "invoicing-ios://widget-access")!))
        #expect(!AppLink.isWidgetAccess(URL(string: "invoicing-ios://other")!))
        #expect(!AppLink.isWidgetAccess(URL(string: "https://widget-access")!))
    }
}
