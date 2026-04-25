// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "QuotaBarApp",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "QuotaBarApp", targets: ["QuotaBarApp"])
    ],
    targets: [
        .executableTarget(
            name: "QuotaBarApp",
            path: "Sources"
        )
    ]
)
