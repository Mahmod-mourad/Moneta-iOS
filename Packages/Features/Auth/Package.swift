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
        .package(path: "../../MonetaNetworking")
    ],
    targets: [
        .target(name: "Auth", dependencies: ["Core", "MonetaNetworking"]),
        .testTarget(name: "AuthTests", dependencies: ["Auth", "Core", "MonetaNetworking"])
    ]
)
