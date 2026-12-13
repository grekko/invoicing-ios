import Foundation

/// The payload of `GET /api/v1/widget` (Invoicing ADR-021, `WidgetSummary`): money as fixed-2 strings, dates ISO 8601.
/// Only the fields the Rechnungs-Widget reads (spec widget.md, "Data").
public struct WidgetSummary: Decodable, Equatable, Sendable {
    public let generatedAt: Date?
    public let year: Int
    public let open: Totals
    public let overdue: Totals
    public let drafts: Totals
    public let paidYtd: Totals
    public let invoices: [Invoice]

    public struct Totals: Decodable, Equatable, Sendable {
        public let count: Int
        public let gross: String
        public let maxDaysOverdue: Int?
    }

    public struct Invoice: Decodable, Equatable, Sendable {
        public let id: Int
        public let number: String?
        public let customer: String
        public let gross: String
        public let dueDate: String?
        public let daysOverdue: Int
        public let overdue: Bool
    }

    public static func decode(_ data: Data) throws -> WidgetSummary {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode(WidgetSummary.self, from: data)
    }

    /// "11.246 €" (decision 2).
    public var openText: String { Format.euro(open.gross) }
    /// "3.100 €".
    public var overdueText: String { Format.euro(overdue.gross) }
    public var paidText: String { Format.euro(paidYtd.gross) }
    public var hasOverdue: Bool { overdue.count > 0 }

    /// The invoice rows of the medium widget (RW-3), in the server's order.
    public func rows(limit: Int) -> [Row] {
        invoices.prefix(limit).map {
            Row(id: $0.id, customer: $0.customer, amount: Format.euro($0.gross), daysOverdue: $0.overdue ? $0.daysOverdue : nil)
        }
    }

    public struct Row: Equatable, Sendable {
        public let id: Int
        public let customer: String
        public let amount: String
        /// Days overdue when the invoice is overdue; nil (no figure, no colour) when it isn't.
        public let daysOverdue: Int?
    }

    /// When Invoicing answered: "17:04" when that is `now`'s day in `zone`, else with the date, "13.12. 17:04" (RW-6).
    public func time(now: Date, in zone: TimeZone = .current) -> String? {
        guard let generatedAt else { return nil }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        let formatter = DateFormatter()
        formatter.locale = Format.de
        formatter.timeZone = zone
        formatter.dateFormat = calendar.isDate(generatedAt, inSameDayAs: now) ? "HH:mm" : "dd.MM. HH:mm"
        return formatter.string(from: generatedAt)
    }

    /// The next local midnight after `date`, when the footer's time must gain its date (RW-6). Calendar days, not
    /// +86 400 s: a DST day has 23 or 25 hours.
    public static func nextMidnight(after date: Date, in zone: TimeZone = .current) -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        return calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: date))!
    }
}

/// Whole euros with German separators, rounded once half away from zero (spec widget.md, decision 2).
public enum Format {
    static let de = Locale(identifier: "de_DE")

    /// "11245.50" → "11.246 €", "0.00" → "0 €", "-5.50" → "−6 €"; unreadable → "–".
    public static func euro(_ amount: String) -> String {
        guard var value = Decimal(string: amount, locale: Locale(identifier: "en_US_POSIX")) else { return "–" }
        var rounded = Decimal()
        NSDecimalRound(&rounded, &value, 0, .plain)  // .plain is half away from zero
        let sign = rounded < 0 ? "\u{2212}" : ""
        return "\(sign)\(rounded.magnitude.formatted(.number.precision(.fractionLength(0)).locale(de)))\u{00A0}€"
    }
}
