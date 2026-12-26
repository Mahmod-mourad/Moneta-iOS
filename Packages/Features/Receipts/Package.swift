// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "Receipts",
    defaultLocalization: "en",
    platforms: [.iOS(.v26)],
    products: [
        .library(name: "Receipts", targets: ["Receipts"])
    ],
    dependencies: [
        .package(path: "../../Core"),
        .package(path: "../../DesignSystem"),
        .package(path: "../../MonetaNetworking"),
        .package(path: "../../NetworkingBridge"),
        .package(path: "../../Sync")
    ],
    targets: [
        .target(
            name: "Receipts",
            dependencies: ["Core", "DesignSystem", "MonetaNetworking", "NetworkingBridge", "Sync"],
            resources: [.process("Resources")]
        ),
        .testTarget(name: "ReceiptsTests", dependencies: ["Receipts", "Core", "MonetaNetworking", "Sync"])
    ]
)
