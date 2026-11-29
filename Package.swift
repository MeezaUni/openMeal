// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "OpenMealCore",
    platforms: [.iOS(.v18), .macOS(.v14)],
    products: [.library(name: "OpenMealCore", targets: ["OpenMealCore"])],
    targets: [
        .target(name: "OpenMealCore", path: "Sources/OpenMealCore"),
        .testTarget(name: "OpenMealCoreTests", dependencies: ["OpenMealCore"], path: "Tests/OpenMealCoreTests")
    ]
)
