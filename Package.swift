// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "SideStickies",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "SideStickies", targets: ["SideStickies"])
    ],
    targets: [
        .executableTarget(
            name: "SideStickies",
            path: "Sources/SideStickies",
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("SwiftUI"),
                .linkedFramework("Carbon")
            ]
        )
    ],
    swiftLanguageModes: [.v5]
)
