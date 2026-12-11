// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "SwanDevice",
    platforms: [
        .macOS(.v14),
        .iOS(.v17),
        .tvOS(.v17)
    ],
    products: [
        .library(name: "SwanDevice", targets: ["SwanDevice"])
    ],
    dependencies: [
        .package(url: "https://github.com/SwanSuite/SwanCore", from: "1.0.0")
    ],
    targets: [
        .target(
            name: "SwanDevice",
            dependencies: [
                .product(
                    name: "SwanCore",
                    package: "SwanCore",
                    condition: .when(platforms: [.iOS])
                )
            ],
            path: "Sources"
        ),
        .testTarget(
            name: "SwanDeviceTests",
            dependencies: ["SwanDevice"],
            path: "Tests"
        )
    ]
)
