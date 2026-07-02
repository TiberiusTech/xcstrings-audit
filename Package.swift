// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "xcstrings-audit",
    platforms: [.macOS(.v13)],
    targets: [
        .executableTarget(
            name: "xcstrings-audit",
            path: "Sources"
        ),
        .testTarget(
            name: "xcstrings-audit-tests",
            dependencies: ["xcstrings-audit"],
            path: "Tests"
        )
    ]
)
