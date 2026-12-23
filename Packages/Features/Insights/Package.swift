// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "Insights",
    defaultLocalization: "en",
    platforms: [.iOS(.v26)],
    products: [
        .library(name: "Insights", targets: ["Insights"])
    ],
    dependencies: [
        .package(path: "../../Core"),
        .package(path: "../../DesignSystem")
    ],
    targets: [
        .target(name: "Insights", dependencies: ["Core", "DesignSystem"], resources: [.process("Resources")]),
        .testTarget(name: "InsightsTests", dependencies: ["Insights", "Core"])
    ]
)
