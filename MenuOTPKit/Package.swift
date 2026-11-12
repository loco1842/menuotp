// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "MenuOTPKit",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "MenuOTPCore", targets: ["MenuOTPCore"]),
        .library(name: "MenuOTPAdapters", targets: ["MenuOTPAdapters"]),
    ],
    targets: [
        // All domain logic. Foundation + CryptoKit only; never reads the clock.
        .target(name: "MenuOTPCore"),
        // Platform adapters (Keychain VaultStore; later QR decoder, hotkey).
        .target(name: "MenuOTPAdapters", dependencies: ["MenuOTPCore"]),
        .testTarget(name: "MenuOTPCoreTests", dependencies: ["MenuOTPCore"]),
    ]
)
