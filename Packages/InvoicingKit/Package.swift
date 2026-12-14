// swift-tools-version: 6.2
import PackageDescription

// Everything of the Rechnungen-App that isn't UIKit, WebKit or WidgetKit glue, so `swift test` runs it on macOS.
let package = Package(
    name: "InvoicingKit",
    platforms: [.iOS(.v26), .macOS(.v15)],
    products: [.library(name: "InvoicingKit", targets: ["InvoicingKit"])],
    targets: [
        .target(name: "InvoicingKit"),
        .testTarget(name: "InvoicingKitTests", dependencies: ["InvoicingKit"]),
    ]
)
