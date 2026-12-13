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
        .executable(name: "lidlock-tests", targets: ["LidLockTests"])
    ],
    targets: [
        .target(
            name: "LidLockLib",
            dependencies: [],
            path: "Sources/LidLockLib"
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
