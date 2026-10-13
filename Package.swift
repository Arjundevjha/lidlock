// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "LidLock",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .library(name: "LidLockLib", targets: ["LidLockLib"]),
        .executable(name: "LidLockApp", targets: ["LidLockApp"]),
        .executable(name: "lidlock-helper", targets: ["LidLockHelper"]),
        .executable(name: "lidlock", targets: ["LidLockCLI"]),
        .executable(name: "lidlock-tests", targets: ["LidLockTests"])
    ],
    targets: [
        .target(
            name: "LidLockLib",
            dependencies: [],
            path: "Sources/LidLockLib"
        ),
        .executableTarget(
            name: "LidLockHelper",
            dependencies: [],
            path: "Sources/LidLockHelper"
        ),
        .executableTarget(
            name: "LidLockCLI",
            dependencies: ["LidLockLib"],
            path: "Sources/LidLockCLI"
        ),
        .executableTarget(
            name: "LidLockApp",
            dependencies: ["LidLockLib"],
            path: "Sources/LidLockApp"
        ),
        .executableTarget(
            name: "LidLockTests",
            dependencies: ["LidLockLib"],
            path: "Tests/LidLockTests"
        )
    ]
)
