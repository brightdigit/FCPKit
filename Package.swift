// swift-tools-version: 6.4
// The swift-tools-version declares the minimum version of Swift required to build this package.

import PackageDescription

let package = Package(
    name: "FCPKit",
    platforms: [
        .macOS(.v13),
        .iOS(.v16),
        .tvOS(.v16),
        .watchOS(.v9)
    ],
    products: [
        .library(
            name: "FCPKit",
            targets: ["FCPKit"]
        ),
        .library(
            name: "FCPKitMediaTools",
            targets: ["FCPKitMediaTools"]
        ),
        .library(
            name: "FCPKitScripting",
            targets: ["FCPKitScripting"]
        ),
        .library(
            name: "FCPXMLDiff",
            targets: ["FCPXMLDiff"]
        ),
        .library(
            name: "FCPKitDSL",
            targets: ["FCPKitDSL"]
        ),
        .library(
            name: "FCPKitDemo",
            targets: ["FCPKitDemo"]
        ),
        .executable(
            name: "fcpxml-generator",
            targets: ["fcpxml-generator"]
        ),
        .executable(
            name: "fcpxml-dsl",
            targets: ["fcpxml-dsl"]
        ),
        .executable(
            name: "fcpxml-diff",
            targets: ["FCPXMLDiffCLI"]
        ),
        .executable(
            name: "FCPKitDemoTool",
            targets: ["FCPKitDemoTool"]
        ),
    ],
    dependencies: [
        .package(url: "https://github.com/CoreOffice/XMLCoder.git", from: "0.17.0")
    ],
    targets: [
        .target(
            name: "FCPKit",
            dependencies: ["XMLCoder"]
        ),
        .target(
            name: "FCPKitMediaTools",
            dependencies: ["FCPKit"]
        ),
        .target(
            name: "FCPKitScripting",
            dependencies: ["FCPKit"]
        ),
        .target(
            name: "FCPXMLDiff",
            dependencies: ["FCPKit", "XMLCoder"]
        ),
        .target(
            name: "FCPKitDSL",
            dependencies: ["FCPKit"]
        ),
        .target(
            name: "FCPKitDemo",
            dependencies: ["FCPKitDSL"],
            resources: [
                .process("Resources")
            ]
        ),
        .executableTarget(
            name: "fcpxml-generator",
            dependencies: ["FCPKitMediaTools"]
        ),
        .executableTarget(
            name: "fcpxml-dsl",
            dependencies: ["FCPKit", "FCPKitDSL", "FCPKitDemo", "FCPKitMediaTools", "FCPKitScripting"]
        ),
        .executableTarget(
            name: "FCPXMLDiffCLI",
            dependencies: ["FCPXMLDiff"]
        ),
        // `swift run FCPKitDemoTool [dir] [--open]` (or Xcode's Run, no
        // arguments) writes `fcpkit-demo/presentation.fcpxml` from
        // `PresentationDocument` and prints its paths; `--open` imports it.
        .executableTarget(
            name: "FCPKitDemoTool",
            dependencies: ["FCPKit", "FCPKitDemo", "FCPKitScripting"]
        ),
        .testTarget(
            name: "FCPKitTests",
            dependencies: ["FCPKit", "FCPKitMediaTools", "FCPXMLDiff", "XMLCoder"],
            exclude: [
                "FeaturePairs",
                // Loaded from disk via #filePath (see XMLFixture.swift), not Bundle.module.
                "Fixtures",
            ],
            resources: [
                .copy("TestData")
            ]
        ),
        .testTarget(
            name: "FCPKitScriptingTests",
            dependencies: ["FCPKitScripting", "FCPKit"]
        ),
        .testTarget(
            name: "FCPKitDSLTests",
            dependencies: ["FCPKitDSL", "FCPKit", "FCPXMLDiff"]
        ),
        .testTarget(
            name: "FCPKitDemoTests",
            dependencies: ["FCPKitDemo", "FCPKit", "FCPKitDSL", "FCPXMLDiff"]
        ),
    ]
)
