// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "MonetaNetworking",
    platforms: [.iOS(.v26), .macOS(.v26)],
    products: [
        .library(name: "MonetaNetworking", targets: ["MonetaNetworking"])
    ],
    targets: [
        .target(name: "MonetaNetworking"),
        // A runnable walk-through of the client with a stub server. Not part of the library product.
        .executableTarget(
            name: "MonetaNetworkingExample",
            dependencies: ["MonetaNetworking"],
            path: "Examples/MonetaNetworkingExample"
        ),
        .testTarget(name: "MonetaNetworkingTests", dependencies: ["MonetaNetworking"])
    ]
)
