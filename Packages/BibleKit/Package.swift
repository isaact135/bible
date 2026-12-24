// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "BibleKit",
    platforms: [.iOS(.v26), .macOS(.v26)],
    products: [.library(name: "BibleKit", targets: ["BibleKit"])],
    targets: [
        // Apple platforms ship SQLite as the SQLite3 module; Linux needs this shim (libsqlite3-dev).
        .systemLibrary(name: "CSQLite", providers: [.apt(["libsqlite3-dev"])]),
        .target(
            name: "BibleKit",
            dependencies: [.target(name: "CSQLite", condition: .when(platforms: [.linux]))]
        ),
        .testTarget(name: "BibleKitTests", dependencies: ["BibleKit"]),
    ]
)
