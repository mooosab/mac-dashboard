// swift-tools-version: 6.2
// Das Swift Package beschreibt, WAS gebaut wird. `swift build` liest diese Datei.

import PackageDescription

let package = Package(
    name: "NotchDashboard",
    platforms: [
        .macOS(.v26) // Wir nutzen aktuelle APIs, ältere macOS-Versionen werden nicht unterstützt.
    ],
    dependencies: [
        // Offline-Berechnung der Gebetszeiten (https://github.com/batoulapps/adhan-swift)
        .package(url: "https://github.com/batoulapps/adhan-swift", from: "1.5.0")
    ],
    targets: [
        // Ein einziges ausführbares Programm. Alle .swift-Dateien unter Sources/NotchDashboard gehören dazu.
        .executableTarget(
            name: "NotchDashboard",
            dependencies: [
                .product(name: "Adhan", package: "adhan-swift")
            ],
            path: "Sources/NotchDashboard"
        )
    ]
)
