// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "ControlChartApp",
    platforms: [.iOS(.v16)],
    products: [
        .library(
            name: "ControlChart",
            targets: ["ControlChart"]
        ),
    ],
    targets: [
        .target(
            name: "ControlChart"
        ),
        .testTarget(
            name: "ControlChartTests",
            dependencies: ["ControlChart"]
        ),
    ]
)
