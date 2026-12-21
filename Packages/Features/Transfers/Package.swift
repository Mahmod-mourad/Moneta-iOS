// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "Transfers",
    defaultLocalization: "en",
    platforms: [.iOS(.v26)],
    products: [
        .library(name: "Transfers", targets: ["Transfers"])
    ],
    dependencies: [
        .package(path: "../../Core"),
        .package(path: "../../DesignSystem"),
        .package(path: "../../MonetaNetworking"),
        .package(path: "../../NetworkingBridge")
    ],
    targets: [
        .target(
            name: "Transfers",
            dependencies: ["Core", "DesignSystem", "MonetaNetworking", "NetworkingBridge"],
            resources: [.process("Resources")]
        ),
        .testTarget(name: "TransfersTests", dependencies: ["Transfers", "Core", "MonetaNetworking"])
    ]
)
