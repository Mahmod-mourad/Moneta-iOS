// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "Budgets",
    defaultLocalization: "en",
    platforms: [.iOS(.v26)],
    products: [
        .library(name: "Budgets", targets: ["Budgets"])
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
            name: "Budgets",
            dependencies: ["Core", "DesignSystem", "MonetaNetworking", "NetworkingBridge", "Sync"],
            resources: [.process("Resources")]
        ),
        .testTarget(name: "BudgetsTests", dependencies: ["Budgets", "Core", "MonetaNetworking", "Sync"])
    ]
)
