// swift-tools-version:5.10
import PackageDescription

let package = Package(
    name: "TXTReader",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(
            name: "TXTReader",
            path: "Sources/TXTReader"
        ),
        .testTarget(
            name: "TXTReaderTests",
            dependencies: ["TXTReader"],
            path: "Tests/TXTReaderTests"
        ),
    ]
)
