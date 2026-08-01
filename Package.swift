// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "ControlChartApp",
    platforms: [.iOS(.v16), .macOS(.v14)],
    products: [
        .library(
            name: "ControlChart",
            targets: ["ControlChart"]
        ),
        .library(
            name: "ControlChartStore",
            targets: ["ControlChartStore"]
        ),
        .library(
            name: "ControlChartRendering",
            targets: ["ControlChartRendering"]
        ),
        .library(
            name: "ControlChartAppUI",
            targets: ["ControlChartAppUI"]
        ),
    ],
    dependencies: [
        .package(url: "https://github.com/duckdb/duckdb-swift", .upToNextMajor(from: .init(1, 0, 0))),
    ],
    targets: [
        .target(
            name: "ControlChart"
        ),
        .target(
            name: "ControlChartStore",
            dependencies: [
                "ControlChart",
                .product(name: "DuckDB", package: "duckdb-swift"),
            ]
        ),
        .testTarget(
            name: "ControlChartTests",
            dependencies: ["ControlChart"]
        ),
        .target(
            name: "ControlChartRendering",
            dependencies: ["ControlChart"]
        ),
        .target(
            name: "ControlChartAppUI",
            dependencies: [
                "ControlChart",
                "ControlChartStore",
                "ControlChartRendering",
            ]
        ),
        .testTarget(
            name: "ControlChartRenderingTests",
            dependencies: ["ControlChartRendering"]
        ),
        .testTarget(
            name: "ControlChartAppUITests",
            dependencies: ["ControlChartAppUI"]
        ),
        .testTarget(
            name: "ControlChartStoreTests",
            dependencies: ["ControlChartStore"]
        ),
        .executableTarget(
            name: "ControlChartAppRunner",
            dependencies: [
                "ControlChart",
                "ControlChartStore",
                "ControlChartRendering",
                "ControlChartAppUI",
            ],
            path: "ControlChartApp",
            exclude: ["Info.plist"]
        ),
    ]
)
