// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "MacStats",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .library(name: "MacStatsCore", targets: ["MacStatsCore"]),
        .executable(name: "MacStats", targets: ["MacStats"])
    ],
    targets: [
        .target(
            name: "CHardwareBridge",
            path: "Sources/CHardwareBridge",
            publicHeadersPath: "include",
            linkerSettings: [
                .linkedFramework("IOKit"),
                .linkedFramework("CoreFoundation")
            ]
        ),
        .target(
            name: "MacStatsCore",
            dependencies: ["CHardwareBridge"],
            path: "Sources/MacStatsCore",
            linkerSettings: [
                .linkedFramework("IOKit"),
                .linkedFramework("Foundation"),
                .linkedFramework("CoreWLAN"),
                .linkedFramework("Metal"),
                .linkedFramework("ServiceManagement"),
                .linkedFramework("AppKit")
            ]
        ),
        .executableTarget(
            name: "MacStats",
            dependencies: ["MacStatsCore"],
            path: "Sources/MacStats",
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("SwiftUI"),
                .linkedFramework("Charts"),
                .linkedFramework("UserNotifications"),
                .linkedFramework("ServiceManagement")
            ]
        ),
        .testTarget(
            name: "MacStatsTests",
            dependencies: ["MacStatsCore"],
            path: "Tests/MacStatsTests"
        )
    ]
)
