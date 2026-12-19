// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "BabyInArmsCore",
    platforms: [.iOS(.v17), .macOS(.v13), .watchOS(.v10)],
    products: [.library(name: "BabyInArmsCore", targets: ["BabyInArmsCore"])],
    targets: [
        .target(name: "BabyInArmsCore"),
        .testTarget(name: "BabyInArmsCoreTests", dependencies: ["BabyInArmsCore"]),
    ]
)
