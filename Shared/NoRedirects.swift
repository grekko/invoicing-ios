import Foundation

/// A URLSession delegate that never follows a redirect, so the caller sees the 3xx itself: a moved page or a sign-in redirect
/// answers differently from an endpoint (spec DF-2, widget.md decision 6). Used by the app and the widget.
final class NoRedirects: NSObject, URLSessionTaskDelegate {
    func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest) async -> URLRequest? { nil }
}
