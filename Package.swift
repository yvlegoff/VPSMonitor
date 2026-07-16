// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "VPSMonitorApp",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(
            name: "VPSMonitorApp",
            path: "Sources/VPSMonitorApp"
        ),
        .testTarget(
            name: "VPSMonitorAppTests",
            dependencies: ["VPSMonitorApp"],
            path: "Tests/VPSMonitorAppTests"
        )
    ]
)
