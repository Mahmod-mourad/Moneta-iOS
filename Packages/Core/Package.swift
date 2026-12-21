// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "Core",
    defaultLocalization: "en",
    platforms: [.iOS(.v26), .macOS(.v26)],
    products: [
        .library(name: "Core", targets: ["Core"])
    ],
    targets: [
        // Objective-C on purpose, to prove interop (ADR 012). Only Core imports it.
        .target(name: "CoreObjC"),
        .target(name: "Core", dependencies: ["CoreObjC"]),
        .testTarget(name: "CoreTests", dependencies: ["Core"])
    ]
)
