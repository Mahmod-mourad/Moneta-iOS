// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "Glance",
    defaultLocalization: "en",
    platforms: [.iOS(.v26)],
    products: [
        .library(name: "Glance", targets: ["Glance"])
    ],
    dependencies: [
        .package(path: "../../Core"),
        .package(path: "../../DesignSystem")
    ],
    targets: [
        .target(
            name: "Glance",
            dependencies: ["Core", "DesignSystem"],
            resources: [.process("Resources")]
        ),
        .testTarget(name: "GlanceTests", dependencies: ["Glance", "Core"])
    ]
)
