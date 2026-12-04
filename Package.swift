// swift-tools-version: 5.9
import PackageDescription
let package = Package(name: "Axis", platforms: [.macOS(.v13)], targets: [
    .target(name: "AxisCore"),
    .executableTarget(name: "Axis", dependencies: ["AxisCore"], exclude: ["Web"]),
    .testTarget(name: "AxisCoreTests", dependencies: ["AxisCore"])
])
