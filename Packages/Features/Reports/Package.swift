// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "Reports",
    defaultLocalization: "en",
    platforms: [.iOS(.v26)],
    products: [
        .library(name: "Reports", targets: ["Reports"])
    ],
    dependencies: [
        .package(path: "../../Core"),
        .package(path: "../../DesignSystem")
    ],
    targets: [
        .target(
            name: "Reports",
            dependencies: ["Core", "DesignSystem"],
            resources: [.process("Resources")]
        ),
        .testTarget(name: "ReportsTests", dependencies: ["Reports", "Core"])
    ]
)
