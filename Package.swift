// swift-tools-version: 6.2
import PackageDescription

let grdb = Target.Dependency.product(name: "GRDB", package: "GRDB.swift")

let package = Package(
    name: "Stopwatch",
    platforms: [.macOS(.v26)],
    dependencies: [
        .package(url: "https://github.com/groue/GRDB.swift.git", from: "7.12.1"),
    ],
    targets: [
        .executableTarget(
            name: "Stopwatch",
            dependencies: [grdb],
            resources: [.embedInCode("Migrations")]
        ),
        .testTarget(name: "StopwatchTests", dependencies: ["Stopwatch", grdb]),
    ]
)
