// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "MenuOTPKit",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "MenuOTPCore", targets: ["MenuOTPCore"]),
        .library(name: "MenuOTPAdapters", targets: ["MenuOTPAdapters"]),
    ],
    dependencies: [
        // The app's only third-party dependency: the configurable global hotkey.
        .package(url: "https://github.com/sindresorhus/KeyboardShortcuts", from: "3.1.0"),
    ],
    targets: [
        // All domain logic. Foundation + CryptoKit only (plus CommonCrypto for PBKDF2 and the AES block
        // cipher, which CryptoKit lacks, and Compression for bounded zip inflating); never reads the clock.
        .target(name: "MenuOTPCore"),
        // Platform adapters (Keychain VaultStore, global hotkey, QR decoder).
        .target(
            name: "MenuOTPAdapters",
            dependencies: [
                "MenuOTPCore",
                .product(name: "KeyboardShortcuts", package: "KeyboardShortcuts"),
            ]
        ),
        .testTarget(name: "MenuOTPCoreTests", dependencies: ["MenuOTPCore"]),
        // The one adapter test: the QR decoder against a committed fixture image.
        .testTarget(
            name: "MenuOTPAdaptersTests",
            dependencies: ["MenuOTPAdapters"],
            resources: [.copy("Fixtures")]
        ),
    ]
)
