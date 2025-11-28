// swift-tools-version:5.7
import PackageDescription

let package = Package(
    name: "Zipenstein",
    platforms: [.macOS(.v12)],
    products: [
        .executable(name: "Zipenstein", targets: ["ComicArchiverApp"]),
    ],
    dependencies: [
        // ZIPFoundation for ZIP handling
        .package(url: "https://github.com/weichsel/ZIPFoundation.git", from: "0.9.12"),
    ],
    targets: [
        .executableTarget(
            name: "ComicArchiverApp",
            dependencies: ["ZIPFoundation"],
            path: "Sources/ComicArchiverApp"
        )
        , .testTarget(
            name: "ZipensteinTests",
            dependencies: ["ComicArchiverApp", "ZIPFoundation"],
            path: "Tests/ZipensteinTests"
        )
    ]
)
