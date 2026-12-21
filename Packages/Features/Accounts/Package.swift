// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "Accounts",
    defaultLocalization: "en",
    platforms: [.iOS(.v26)],
    products: [
        .library(name: "Accounts", targets: ["Accounts"])
    ],
    dependencies: [
        .package(path: "../../Core"),
        .package(path: "../../DesignSystem"),
        .package(path: "../../MonetaNetworking"),
        .package(path: "../../NetworkingBridge")
    ],
    targets: [
        .target(
            name: "Accounts",
            dependencies: ["Core", "DesignSystem", "MonetaNetworking", "NetworkingBridge"],
            resources: [.process("Resources")]
        ),
        .testTarget(name: "AccountsTests", dependencies: ["Accounts", "Core", "MonetaNetworking"])
    ]
)
