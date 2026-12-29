// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "PairFitAPI",
    platforms: [
        .iOS(.v16),
        .macOS(.v13),
    ],
    products: [
        .library(name: "PairFitAPI", targets: ["PairFitAPI"]),
    ],
    targets: [
        .target(
            name: "PairFitAPI",
            exclude: [
                "openapi.yaml",
                "openapi-generator-config.yaml",
            ]
        ),
    ]
)
