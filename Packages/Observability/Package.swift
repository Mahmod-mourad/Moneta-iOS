// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "Observability",
    platforms: [.iOS(.v26)],
    products: [
        .library(name: "Observability", targets: ["Observability"])
    ],
    dependencies: [
        .package(path: "../Core")
    ],
    targets: [
        .target(name: "Observability", dependencies: ["Core"]),
        .testTarget(name: "ObservabilityTests", dependencies: ["Observability"])
    ]
)
