// swift-tools-version: 6.3
// The swift-tools-version declares the minimum version of Swift required to build this package.

import PackageDescription

let package = Package(
    name: "lab01",
    targets: [
        .executableTarget(
            name: "lab01",
            path: "code",
            // sources: ["code", "test"]
        ),

    ],
    swiftLanguageModes: [.v5]
)
