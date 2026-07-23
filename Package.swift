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
        .library(
            name: "ControlChartStore",
            targets: ["ControlChartStore"]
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
        .testTarget(
            name: "ControlChartStoreTests",
            dependencies: ["ControlChartStore"]
        ),
    ]
)
