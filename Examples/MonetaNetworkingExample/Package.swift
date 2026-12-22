// swift-tools-version: 6.2
import PackageDescription

// A runnable walk-through of MonetaNetworking with a stub server. It lives outside the library's own
// package so the library keeps a plain test scheme. Run it with: swift run
let package = Package(
    name: "MonetaNetworkingExample",
    platforms: [.macOS(.v26)],
    dependencies: [
        .package(path: "../../Packages/MonetaNetworking")
    ],
    targets: [
        .executableTarget(
            name: "MonetaNetworkingExample",
            dependencies: [.product(name: "MonetaNetworking", package: "MonetaNetworking")],
            path: "Sources"
        )
    ]
)
