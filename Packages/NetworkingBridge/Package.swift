// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "NetworkingBridge",
    platforms: [.iOS(.v26), .macOS(.v26)],
    products: [
        .library(name: "NetworkingBridge", targets: ["NetworkingBridge"])
    ],
    dependencies: [
        .package(path: "../Core"),
        .package(path: "../MonetaNetworking")
    ],
    targets: [
        .target(name: "NetworkingBridge", dependencies: ["Core", "MonetaNetworking"]),
        .testTarget(name: "NetworkingBridgeTests", dependencies: ["NetworkingBridge", "Core", "MonetaNetworking"])
    ]
)
