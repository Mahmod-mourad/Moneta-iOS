// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "Transactions",
    defaultLocalization: "en",
    platforms: [.iOS(.v26)],
    products: [
        .library(name: "Transactions", targets: ["Transactions"])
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
            name: "Transactions",
            dependencies: ["Core", "DesignSystem", "MonetaNetworking", "NetworkingBridge", "Sync"],
            resources: [.process("Resources")]
        ),
        .testTarget(name: "TransactionsTests", dependencies: ["Transactions", "Core", "MonetaNetworking", "Sync"])
    ]
)
