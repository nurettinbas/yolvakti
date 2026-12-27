// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "YolvaktiCore",
    platforms: [.macOS(.v26), .iOS(.v26)],
    products: [.library(name: "YolvaktiCore", targets: ["YolvaktiCore"])],
    targets: [
        .target(name: "YolvaktiCore"),
        .testTarget(name: "YolvaktiCoreTests", dependencies: ["YolvaktiCore"]),
    ]
)
