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
        .package(path: "../../DesignSystem")
    ],
    targets: [
        .target(
            name: "Receipts",
            dependencies: ["Core", "DesignSystem"],
            resources: [.process("Resources")]
        ),
        .testTarget(name: "ReceiptsTests", dependencies: ["Receipts", "Core"])
    ]
)
