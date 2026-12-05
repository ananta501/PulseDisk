// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "PulseDisk",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .library(name: "PulseDiskCore", targets: ["PulseDiskCore"]),
        .executable(name: "PulseDisk", targets: ["PulseDisk"]),
        .executable(name: "PulseDiskSelfTest", targets: ["PulseDiskSelfTest"])
    ],
    targets: [
        .target(
            name: "CPulseDiskBridge",
            path: "Sources/CPulseDiskBridge",
            publicHeadersPath: "include",
            linkerSettings: [
                .linkedFramework("IOKit"),
                .linkedFramework("CoreFoundation")
            ]
        ),
        .target(
            name: "PulseDiskCore",
            dependencies: ["CPulseDiskBridge"],
            path: "Sources/PulseDiskCore"
        ),
        .executableTarget(
            name: "PulseDisk",
            dependencies: ["PulseDiskCore"],
            path: "Sources/PulseDisk",
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("SwiftUI"),
                .linkedFramework("Charts"),
                .linkedFramework("IOKit")
            ]
        ),
        .executableTarget(
            name: "PulseDiskSelfTest",
            dependencies: ["PulseDiskCore"],
            path: "Sources/PulseDiskSelfTest"
        )
    ]
)
