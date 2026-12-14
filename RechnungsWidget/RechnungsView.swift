import InvoicingKit
import SwiftUI
import WidgetKit

/// The Rechnungs-Widget's three forms (spec RW-1 to RW-9). Overdue is orange with the word and the warning symbol;
/// nothing overdue is plain, never green (AGENTS.md, Colour). Home Screen: black background, white text, always.
struct RechnungsView: View {
    static let rows = 3
    let entry: Entry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        Group {
            if entry.problem == .needsAccess {
                message(String(localized: "widget.access.missing", defaultValue: "Zugang fehlt"),
                        String(localized: "widget.access.hint", defaultValue: "Tippen › Widget-Zugang"))
                    .widgetURL(AppLink.widgetAccess)  // RW-4, WA-1
            } else if let summary = entry.summary {
                switch family {
                case .accessoryRectangular: lockScreen(summary)
                case .systemMedium: medium(summary)
                default: small(summary)
                }
            } else {
                message(String(localized: "widget.unreachable", defaultValue: "Rechnungen nicht erreichbar"), nil)
            }
        }
        .environment(\.colorScheme, family == .accessoryRectangular ? colorScheme : .dark)
    }

    @Environment(\.colorScheme) private var colorScheme

    // MARK: Forms

    private func small(_ summary: WidgetSummary) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            totals(summary)
            Spacer(minLength: 0)
            overdueLine(summary, font: .caption)
            footer(summary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func medium(_ summary: WidgetSummary) -> some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                totals(summary)
                overdueLine(summary, font: .caption)
                Spacer(minLength: 0)
                Text("\(String(format: String(localized: "widget.paid", defaultValue: "Bezahlt %d"), summary.year))  \(summary.paidText)")
                    .font(.caption2).monospacedDigit().foregroundStyle(.secondary)
                if summary.drafts.count > 0 {
                    Text(String(localized: "widget.drafts", defaultValue: "\(summary.drafts.count) Entwürfe"))
                        .font(.caption2).foregroundStyle(.secondary)
                }
                footer(summary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            VStack(alignment: .leading, spacing: 6) {
                ForEach(summary.rows(limit: Self.rows), id: \.id) { row in invoiceRow(row) }
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    /// RW-7: monochrome, so the word and symbol carry the overdue state alone.
    private func lockScreen(_ summary: WidgetSummary) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("\(String(localized: "widget.open", defaultValue: "Offen")) \(summary.openText)")
                .font(.headline).monospacedDigit()
            overdueLine(summary, font: .caption, tinted: false)
            if entry.problem == .stale { footer(summary) }  // RW-7: the same words as RW-5
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: Parts

    /// RW-1, RW-9: the open total, one line, shrinking to 85 % before it is cut.
    private func totals(_ summary: WidgetSummary) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(String(localized: "widget.open", defaultValue: "Offen")).font(.caption).foregroundStyle(.secondary)
            Text(summary.openText)
                .font(.title2.weight(.semibold)).monospacedDigit()
                .lineLimit(1).minimumScaleFactor(0.85)
            Text("\(summary.open.count)").font(.caption2).foregroundStyle(.secondary)
        }
    }

    /// RW-2: "⚠ Überfällig 2 · 3.100 €" in orange, or "Nichts überfällig" plain. Where one line is too narrow (the
    /// small widget, six-figure amounts) the amount goes on a second line instead of being cut.
    @ViewBuilder
    private func overdueLine(_ summary: WidgetSummary, font: Font, tinted: Bool = true) -> some View {
        if summary.hasOverdue {
            let label = "\(String(localized: "widget.overdue", defaultValue: "Überfällig")) \(summary.overdue.count)"
            Label {
                ViewThatFits(in: .horizontal) {
                    Text("\(label) · \(summary.overdueText)").lineLimit(1)
                    VStack(alignment: .leading, spacing: 0) {
                        Text(label)
                        Text(summary.overdueText).lineLimit(1).minimumScaleFactor(0.85)
                    }
                }
                .monospacedDigit()
            } icon: {
                Image(systemName: "exclamationmark.triangle.fill")
            }
            .font(font)
            .foregroundStyle(tinted ? Color.orange : Color.primary)
        } else {
            Text(String(localized: "widget.overdue.none", defaultValue: "Nichts überfällig")).font(font)
        }
    }

    /// RW-3: customer, amount, and the days overdue in orange after the symbol when overdue.
    private func invoiceRow(_ row: WidgetSummary.Row) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(row.customer).font(.caption).lineLimit(1).truncationMode(.tail)
            HStack(spacing: 4) {
                Text(row.amount).font(.caption2).monospacedDigit().foregroundStyle(.secondary)
                if let days = row.daysOverdue {
                    Label(String(format: String(localized: "widget.overdue.days", defaultValue: "%d T"), days),
                          systemImage: "exclamationmark.triangle.fill")
                        .font(.caption2).monospacedDigit().foregroundStyle(.orange)
                }
            }
        }
    }

    /// RW-5, RW-6: the time of the answer, and "nicht aktualisiert" in yellow when it is an old one.
    private func footer(_ summary: WidgetSummary) -> some View {
        let time = summary.time(now: entry.date) ?? ""
        let stale = entry.problem == .stale
        let word = String(localized: "widget.stale", defaultValue: "nicht aktualisiert")
        return ViewThatFits(in: .horizontal) {
            Text(stale ? "\(time) · \(word)" : time).lineLimit(1)
            VStack(alignment: .leading, spacing: 0) {
                Text(time)
                Text(word)
            }
        }
        .font(.caption2).monospacedDigit()
        .foregroundStyle(stale ? Color.yellow : Color.secondary)
    }

    private func message(_ title: String, _ detail: String?) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.headline)
            if let detail { Text(detail).font(.caption).foregroundStyle(.secondary) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
