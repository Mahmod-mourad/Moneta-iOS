// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "Settings",
    defaultLocalization: "en",
    platforms: [.iOS(.v26)],
    products: [
        .library(name: "Settings", targets: ["Settings"])
    ],
    dependencies: [
        .package(path: "../../DesignSystem")
    ],
    targets: [
        .target(
            name: "Settings",
            dependencies: ["DesignSystem"],
            resources: [.process("Resources")]
        ),
        .testTarget(name: "SettingsTests", dependencies: ["Settings"])
    ]
)
