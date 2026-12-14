import Foundation
import Security
import Testing
@testable import InvoicingKit

@Suite struct WidgetAPITests {
    let api = WidgetAPI(base: base)
    let json = ["Content-Type": "application/json; charset=utf-8"]

    @Test func noBearerTokenSendsNothing() {  // RW-4
        #expect(api.request(WidgetTokens()) == nil)
        #expect(api.request(WidgetTokens(apiToken: " \n")) == nil)
    }

    @Test func bearerAloneUnderTheBypass() throws {  // decision 6, contract item 6
        let request = try #require(api.request(WidgetTokens(apiToken: " abc\n")))
        #expect(request.url?.absoluteString == "https://invoicing.grekko.de/api/v1/widget")
        #expect(request.value(forHTTPHeaderField: "Authorization") == "Bearer abc")
        #expect(request.value(forHTTPHeaderField: "CF-Access-Client-Id") == nil)
        #expect(request.value(forHTTPHeaderField: "CF-Access-Client-Secret") == nil)
    }

    @Test func serviceTokenGoesAlongWhenStored() throws {
        let request = try #require(api.request(WidgetTokens(apiToken: "abc", clientID: "id.access", clientSecret: "s3")))
        #expect(request.value(forHTTPHeaderField: "CF-Access-Client-Id") == "id.access")
        #expect(request.value(forHTTPHeaderField: "CF-Access-Client-Secret") == "s3")
        let half = try #require(api.request(WidgetTokens(apiToken: "abc", clientID: "id.access")))
        #expect(half.value(forHTTPHeaderField: "CF-Access-Client-Id") == nil)
    }

    @Test func outcomes() throws {  // RW-4, RW-5
        let data = try payload("widget.json")
        guard case .summary = api.outcome(data: data, response: response(200, headers: json)) else {
            Issue.record("200 JSON is a summary"); return
        }
        #expect(api.outcome(data: nil, response: response(401)) == .needsAccess)
        #expect(api.outcome(data: nil, response: response(403)) == .needsAccess)
        #expect(api.outcome(data: nil, response: response(429)) == .keepLast)
        #expect(api.outcome(data: nil, response: response(503)) == .keepLast)
        #expect(api.outcome(data: nil, response: response(302)) == .keepLast)
        #expect(api.outcome(data: Data("<html>".utf8), response: response(200, headers: ["Content-Type": "text/html"])) == .keepLast)
        #expect(api.outcome(data: data, response: response(200, url: URL(string: "https://grekko.cloudflareaccess.com/")!, headers: json)) == .keepLast)
        #expect(api.outcome(data: nil, response: nil) == .keepLast)
        #expect(api.outcome(data: Data(#"{"year":"x"}"#.utf8), response: response(200, headers: json)) == .keepLast)  // 200 JSON that doesn't decode
    }
}

@Suite struct WidgetSummaryTests {
    func summary() throws -> WidgetSummary { try WidgetSummary.decode(payload("widget.json")) }

    @Test func figures() throws {  // RW-1, RW-2
        let s = try summary()
        #expect(s.openText == "11.246\u{00A0}€")
        #expect(s.open.count == 5)
        #expect(s.hasOverdue)
        #expect(s.overdue.count == 2)
        #expect(s.overdueText == "3.100\u{00A0}€")
        #expect(s.paidText == "99.960\u{00A0}€")
        #expect(s.drafts.count == 3)
        #expect(s.year == 2026)
    }

    @Test func rows() throws {  // RW-3
        let rows = try summary().rows(limit: 3)
        #expect(rows.map(\.customer) == ["Beispiel Software GmbH & Co. KG", "Acme GmbH", "Muster AG"])
        #expect(rows.map(\.daysOverdue) == [34, 9, nil])
        #expect(rows[2].amount == "5.000\u{00A0}€")
    }

    @Test func euros() {  // decision 2, RW-9
        #expect(Format.euro("11245.50") == "11.246\u{00A0}€")
        #expect(Format.euro("0.00") == "0\u{00A0}€")
        #expect(Format.euro("0.49") == "0\u{00A0}€")
        #expect(Format.euro("2.50") == "3\u{00A0}€")
        #expect(Format.euro("-5.50") == "\u{2212}6\u{00A0}€")
        #expect(Format.euro("123456.78") == "123.457\u{00A0}€")
        #expect(Format.euro("x") == "–")
    }

    @Test func time() throws {  // RW-6
        let zone = TimeZone(identifier: "Europe/Berlin")!
        let s = try summary()  // generated 2026-12-13 17:04 +01:00
        let sameDay = ISO8601DateFormatter().date(from: "2026-12-13T23:59:00+01:00")!
        let nextDay = ISO8601DateFormatter().date(from: "2026-12-14T00:01:00+01:00")!
        #expect(s.time(now: sameDay, in: zone) == "17:04")
        #expect(s.time(now: nextDay, in: zone) == "13.12. 17:04")
        #expect(WidgetSummary.nextMidnight(after: sameDay, in: zone) == ISO8601DateFormatter().date(from: "2026-12-14T00:00:00+01:00"))
    }

    @Test func nextMidnightAcrossDST() {  // RW-6: 2026-03-29 has 23 hours in Berlin, 2026-10-25 has 25
        let zone = TimeZone(identifier: "Europe/Berlin")!
        let iso = ISO8601DateFormatter()
        for (now, midnight) in [("2026-03-28T12:00:00+01:00", "2026-03-29T00:00:00+01:00"),
                                ("2026-03-29T12:00:00+02:00", "2026-03-30T00:00:00+02:00"),
                                ("2026-10-24T12:00:00+02:00", "2026-10-25T00:00:00+02:00"),
                                ("2026-10-25T12:00:00+01:00", "2026-10-26T00:00:00+01:00")] {
            #expect(WidgetSummary.nextMidnight(after: iso.date(from: now)!, in: zone) == iso.date(from: midnight), "\(now)")
        }
    }
}

@Suite struct WidgetAccessTests {
    @Test func oneLineIsTheBearerToken() {  // WA-3
        #expect(WidgetAccess.parse("  abc \n") == .apiToken("abc"))
        #expect(WidgetAccess.items(.apiToken("abc")).map(\.0) == [.apiToken])
    }

    @Test func threeLinesAreAllThree() {  // WA-2
        #expect(WidgetAccess.parse("abc\n\n id.access\r\nsecret\n") == .all(apiToken: "abc", clientID: "id.access", clientSecret: "secret"))
        #expect(WidgetAccess.items(.all(apiToken: "a", clientID: "b", clientSecret: "c")).map(\.0) == [.apiToken, .clientID, .clientSecret])
    }

    @Test func anythingElseIsNothing() {  // WA-4
        for text in [nil, "", " \n ", "a\nb", "a\nb\nc\nd"] as [String?] {
            #expect(WidgetAccess.parse(text) == nil)
        }
    }

    @Test func keychainQueries() {  // decision 1, WA-5
        let keychain = Keychain(accessGroup: "G42DG8HWAK.de.grekko.invoicing-ios.shared")
        let add = keychain.addQuery(.clientSecret, "s")
        #expect(add[kSecAttrService as String] as? String == "de.grekko.invoicing-ios.widget")
        #expect(add[kSecAttrAccount as String] as? String == "cf-access-client-secret")
        #expect(add[kSecAttrAccessGroup as String] as? String == "G42DG8HWAK.de.grekko.invoicing-ios.shared")
        #expect(add[kSecAttrAccessible as String] as? String == kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly as String)
        #expect(add[kSecValueData as String] as? Data == Data("s".utf8))
        #expect(keychain.readQuery(.apiToken)[kSecAttrAccount as String] as? String == "api-token")
        #expect(keychain.readQuery(.apiToken)[kSecValueData as String] == nil)
    }
}
