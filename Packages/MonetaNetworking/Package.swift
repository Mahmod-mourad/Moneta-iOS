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
        .testTarget(name: "MonetaNetworkingTests", dependencies: ["MonetaNetworking"])
    ]
)
