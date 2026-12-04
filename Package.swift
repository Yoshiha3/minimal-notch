// swift-tools-version: 6.0

import Foundation
import PackageDescription

// Command Line Tools 単体環境で Swift Testing のマクロプラグインを確実に解決するための設定
let cltTestingPluginPath = "/Library/Developer/CommandLineTools/usr/lib/swift/host/plugins/testing"
let testSwiftSettings: [SwiftSetting] = FileManager.default.fileExists(atPath: cltTestingPluginPath)
    ? [.unsafeFlags(["-plugin-path", cltTestingPluginPath])]
    : []

let package = Package(
    name: "minimal-notch",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .library(name: "MinimalNotchCore", targets: ["MinimalNotchCore"]),
        .library(name: "MinimalNotchWidgets", targets: ["MinimalNotchWidgets"]),
        .executable(name: "MinimalNotchApp", targets: ["MinimalNotchApp"]),
    ],
    targets: [
        .target(
            name: "MinimalNotchCore"
        ),
        .target(
            name: "MinimalNotchWidgets",
            dependencies: ["MinimalNotchCore"]
        ),
        .executableTarget(
            name: "MinimalNotchApp",
            dependencies: ["MinimalNotchCore", "MinimalNotchWidgets"]
        ),
        .testTarget(
            name: "MinimalNotchCoreTests",
            dependencies: ["MinimalNotchCore"],
            swiftSettings: testSwiftSettings
        ),
        .testTarget(
            name: "MinimalNotchWidgetsTests",
            dependencies: ["MinimalNotchWidgets", "MinimalNotchCore"],
            swiftSettings: testSwiftSettings
        ),
    ]
)
