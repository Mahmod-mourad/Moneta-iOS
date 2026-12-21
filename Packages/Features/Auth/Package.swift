// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "Auth",
    defaultLocalization: "en",
    platforms: [.iOS(.v26)],
    products: [
        .library(name: "Auth", targets: ["Auth"])
    ],
    dependencies: [
        .package(path: "../../Core"),
        .package(path: "../../DesignSystem"),
        .package(path: "../../MonetaNetworking")
    ],
    targets: [
        .target(
            name: "Auth",
            dependencies: ["Core", "DesignSystem", "MonetaNetworking"],
            resources: [.process("Resources")]
        ),
        .testTarget(name: "AuthTests", dependencies: ["Auth", "Core", "MonetaNetworking"])
    ]
)
