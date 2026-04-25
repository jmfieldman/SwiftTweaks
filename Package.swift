// swift-tools-version:5.9

import PackageDescription

let package = Package(
    name: "SwiftTweaks",
    platforms: [
        .iOS(.v17),
        .macOS(.v14),
        .tvOS(.v17),
        .watchOS(.v10),
    ],
    products: [
        .library(name: "SwiftTweaks", targets: ["SwiftTweaks"]),
    ],
    dependencies: [
        .package(url: "https://github.com/jmfieldman/SwiftAsyncEx.git", from: "1.5.0"),
    ],
    targets: [
        .target(
            name: "SwiftTweaks",
            dependencies: [
                .product(name: "SwiftAsyncEx", package: "SwiftAsyncEx"),
            ],
            path: "Sources/SwiftTweaks"
        ),
        .testTarget(
            name: "SwiftTweaksTests",
            dependencies: ["SwiftTweaks"],
            path: "Tests/SwiftTweaksTests"
        ),
    ]
)
