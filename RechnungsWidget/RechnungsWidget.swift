import InvoicingKit
import SwiftUI
import WidgetKit

@main
struct RechnungsWidgetBundle: WidgetBundle {
    var body: some Widget { RechnungsWidget() }
}

/// The Rechnungs-Widget (docs/spec/widget.md): open, overdue and paid-this-year figures from `/api/v1/widget`.
struct RechnungsWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "Rechnungen", provider: Provider()) { entry in
            RechnungsView(entry: entry)
                .containerBackground(.black, for: .widget)
        }
        .configurationDisplayName(String(localized: "widget.name", defaultValue: "Rechnungen"))
        .description(String(localized: "widget.description", defaultValue: "Offene und überfällige Rechnungen."))
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular])
    }
}

struct Entry: TimelineEntry {
    enum Problem { case needsAccess, stale }
    var date = Date.now
    var summary: WidgetSummary?
    var problem: Problem?
}

struct Provider: TimelineProvider {
    /// Release always asks invoicing.grekko.de; Debug reads `InvoicingBaseURL` from Info.plist (build setting
    /// `INVOICING_BASE_URL`), so a simulator build can point at bin/stub-server. The widget can't read the app's defaults.
    static let api: WidgetAPI = {
        #if DEBUG
        if let value = Bundle.main.object(forInfoDictionaryKey: "InvoicingBaseURL") as? String, let url = URL(string: value) {
            return WidgetAPI(base: url)
        }
        #endif
        return WidgetAPI(base: URL(string: "https://invoicing.grekko.de")!)
    }()

    /// The last good answer, in the extension's own container (decision 4): WidgetKit never hands back the last entry.
    static let lastFile = URL.applicationSupportDirectory.appending(path: "letzte-antwort.json")

    func placeholder(in context: Context) -> Entry { Entry(summary: .sample) }

    func getSnapshot(in context: Context, completion: @escaping @Sendable (Entry) -> Void) {
        if context.isPreview { return completion(Entry(summary: .sample)) }
        Task { completion(await entry()) }
    }

    /// A second entry at the next local midnight, so the footer gains its date (RW-6) even when iOS doesn't reload.
    func getTimeline(in context: Context, completion: @escaping @Sendable (Timeline<Entry>) -> Void) {
        Task {
            let entry = await entry()
            var midnight = entry
            midnight.date = WidgetSummary.nextMidnight(after: entry.date)
            completion(Timeline(entries: [entry, midnight], policy: .after(.now.addingTimeInterval(15 * 60))))
        }
    }

    func entry() async -> Entry {
        let api = Self.api
        guard let request = api.request(Keychain.shared.tokens()) else { return Entry(problem: .needsAccess) }
        let answer = try? await URLSession.shared.data(for: request, delegate: NoRedirects())
        switch api.outcome(data: answer?.0, response: answer?.1) {
        case .summary(let summary):
            try? FileManager.default.createDirectory(at: Self.lastFile.deletingLastPathComponent(), withIntermediateDirectories: true)
            try? answer?.0.write(to: Self.lastFile)
            return Entry(summary: summary)
        case .needsAccess:
            return Entry(problem: .needsAccess)
        case .keepLast:
            let last = (try? Data(contentsOf: Self.lastFile)).flatMap { try? WidgetSummary.decode($0) }
            return Entry(summary: last, problem: .stale)
        }
    }
}

/// Only an answer from Invoicing itself counts (decision 6): a redirect (Access) is not followed.
private final class NoRedirects: NSObject, URLSessionTaskDelegate {
    func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest) async -> URLRequest? { nil }
}

extension WidgetSummary {
    /// The widget gallery's preview: made-up figures, never real ones.
    static let sample = try? WidgetSummary.decode(Data("""
        {"generated_at":"2026-12-13T09:00:00+01:00","year":2026,
         "open":{"count":4,"gross":"8400.00"},"overdue":{"count":1,"gross":"1190.00","max_days_overdue":12},
         "drafts":{"count":2,"gross":"3000.00"},"paid_ytd":{"count":18,"gross":"86000.00"},
         "invoices":[{"id":1,"number":"RE-1","customer":"Beispiel GmbH","gross":"1190.00","due_date":"2026-12-01","days_overdue":12,"overdue":true},
                     {"id":2,"number":"RE-2","customer":"Muster AG","gross":"4000.00","due_date":"2026-12-20","days_overdue":0,"overdue":false},
                     {"id":3,"number":"RE-3","customer":"Acme GmbH","gross":"3210.00","due_date":"2026-12-24","days_overdue":0,"overdue":false}]}
        """.utf8))
}
