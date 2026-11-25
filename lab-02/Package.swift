// swift-tools-version: 6.4
// The swift-tools-version declares the minimum version of Swift required to build this package.

import PackageDescription

let package = Package(
    name: "lab02",
    platforms: [.macOS(.v26)],
    targets: [
        .executableTarget(
            name: "code/lab02",
            dependencies: ["MatrixMultiply"],
            path: "code/lab02"
        ),
        .target(
            name: "MatrixMultiply",
            path: "code/MatrixMultiply",
        ),
        .testTarget(
            name: "MatrixMultiplyTests",
            dependencies: ["MatrixMultiply"],
            path: "code/Tests",
            exclude: ["data"]
        )
    ],
)
