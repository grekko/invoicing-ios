import Foundation

/// The pure parts of the Anmeldung (spec anmeldung-and-browse.md): which page is Invoicing's own sign-in.
public enum Anmeldung {
    /// Invoicing's own sign-in page (Rails 8 authentication): a page that loads, but is no signed-in page (AB-2, AM-3).
    public static func isSignInPage(_ url: URL, base: URL) -> Bool {
        url.host() == base.host() && url.path() == "/session/new"
    }
}
