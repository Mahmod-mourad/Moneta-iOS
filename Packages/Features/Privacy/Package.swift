// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "Privacy",
    defaultLocalization: "en",
    platforms: [.iOS(.v26)],
    products: [
        .library(name: "Privacy", targets: ["Privacy"])
    ],
    dependencies: [
        .package(path: "../../Core"),
        .package(path: "../../DesignSystem")
    ],
    targets: [
        .target(
            name: "Privacy",
            dependencies: ["Core", "DesignSystem"],
            resources: [.process("Resources")]
        ),
        .testTarget(name: "PrivacyTests", dependencies: ["Privacy"])
    ]
)
