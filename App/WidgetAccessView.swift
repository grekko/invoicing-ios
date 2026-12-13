import InvoicingKit
import SwiftUI
import UIKit
import WidgetKit

/// Widget-Zugang (spec widget-access.md): puts the Rechnungs-Widget's tokens from the clipboard into the shared
/// Keychain. Shows only whether each is stored, never a value, and has no field to type into (decision 3).
struct WidgetAccessView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var tokens = Keychain.shared.tokens()
    @State private var result: Result?

    enum Result { case saved, invalid }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Text(String(localized: "access.body", defaultValue: "Kopiere am Mac den Zugang in die Zwischenablage und setze ihn hier ein. Die Werte bleiben nur im Schlüsselbund dieses iPhones."))
                }
                Section {
                    row(String(localized: "access.token", defaultValue: "Widget-Schlüssel"), stored: tokens.apiToken != nil)
                    row(String(localized: "access.service", defaultValue: "Cloudflare-Zugang"), stored: tokens.serviceToken != nil)
                }
                Section {
                    PasteButton(payloadType: String.self) { strings in
                        Task { @MainActor in paste(strings.joined(separator: "\n")) }
                    }
                } footer: {
                    switch result {
                    case .saved:
                        Label(String(localized: "access.saved", defaultValue: "Gespeichert."), systemImage: "checkmark.circle")
                    case .invalid:
                        Label(String(localized: "access.invalid", defaultValue: "Die Zwischenablage enthält keinen Zugang (1 oder 3 Zeilen)."),
                              systemImage: "exclamationmark.triangle.fill")
                            .foregroundStyle(.orange)
                    case nil:
                        EmptyView()
                    }
                }
            }
            .navigationTitle(String(localized: "access.title", defaultValue: "Widget-Zugang"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(String(localized: "access.done", defaultValue: "Fertig")) { dismiss() }
                }
            }
        }
    }

    /// Stored or missing, with an icon as the second signal next to the word (AGENTS.md, Colour).
    private func row(_ title: String, stored: Bool) -> some View {
        HStack {
            Text(title)
            Spacer()
            Label(stored ? String(localized: "access.stored", defaultValue: "gespeichert")
                         : String(localized: "access.missing", defaultValue: "fehlt"),
                  systemImage: stored ? "checkmark.circle" : "minus.circle")
                .foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
    }

    /// WA-2 to WA-4: one or three lines are written (update, else add), then the clipboard is emptied and the widget
    /// reloads; anything else writes nothing and leaves the clipboard.
    private func paste(_ text: String) {
        guard let paste = WidgetAccess.parse(text) else {
            result = .invalid
            return
        }
        for (account, value) in WidgetAccess.items(paste) {
            let status = Keychain.shared.write(account, value)
            if status != errSecSuccess { log.error("Keychain write \(account.rawValue, privacy: .public): \(status)") }
        }
        UIPasteboard.general.items = []
        WidgetCenter.shared.reloadAllTimelines()
        tokens = Keychain.shared.tokens()
        result = .saved
        log.info("Widget-Zugang saved (\(WidgetAccess.items(paste).count) items)")
    }
}
