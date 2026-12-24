// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "VoiceTodoer",
    platforms: [
        .macOS("26.0")
    ],
    products: [
        .executable(name: "VoiceTodoer", targets: ["VoiceTodoer"])
    ],
    targets: [
        .executableTarget(
            name: "VoiceTodoer",
            path: "Sources/VoiceTodoer"
        ),
        .testTarget(
            name: "VoiceTodoerTests",
            dependencies: ["VoiceTodoer"],
            path: "Tests/VoiceTodoerTests"
        )
    ]
)
