// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Remark",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "Remark", targets: ["App"])
    ],
    dependencies: [
        .package(
            url: "https://github.com/swiftlang/swift-cmark.git",
            revision: "437611671145d47e6d9679761b8a5987766f4ae5"
        ),
        .package(
            url: "https://github.com/sparkle-project/Sparkle.git",
            exact: "2.11.1"
        )
    ],
    targets: [
        .target(
            name: "CMarkBridge",
            dependencies: [
                .product(name: "cmark-gfm", package: "swift-cmark"),
                .product(name: "cmark-gfm-extensions", package: "swift-cmark")
            ],
            publicHeadersPath: "include"
        ),
        .executableTarget(
            name: "App",
            dependencies: [
                "CMarkBridge",
                .product(name: "Sparkle", package: "Sparkle")
            ]
        ),
        .testTarget(
            name: "AppTests",
            dependencies: ["App"]
        )
    ]
)
