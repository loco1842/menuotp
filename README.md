# MenuOTP

A personal macOS menubar TOTP app (macOS 14+). See `GLOSSARY.md` for vocabulary and `docs/adr/` for decisions.

## Layout

- `MenuOTPKit/`: local Swift package
  - `MenuOTPCore`: all domain logic (Account, Code generation, Vault, VaultStore). Foundation + CryptoKit only. This is the test seam.
  - `MenuOTPAdapters`: platform adapters (Keychain VaultStore, global hotkey, Vision QR decoder, ScreenCaptureKit region capture).
  - `Tests/MenuOTPCoreTests`: Swift Testing, in-memory VaultStore, explicit dates.
  - `Tests/MenuOTPAdaptersTests`: the QR decoder against a committed fixture PNG (`Fixtures/otpauth-qr.png`, made once with CoreImage).
- `MenuOTP/`: the app's sources. The folder is a synchronized group, so adding files never edits the `.pbxproj`.
- `MenuOTP.xcodeproj`: the app target (`dev.loco.menuotp`, `LSUIElement`). The shared scheme is `MenuOTP`.

## Gates

Both must pass before a change lands:

```bash
# 1. Core tests
swift test --package-path MenuOTPKit

# 2. App build (unsigned, local DerivedData)
xcodebuild -project MenuOTP.xcodeproj -scheme MenuOTP -derivedDataPath DerivedData CODE_SIGNING_ALLOWED=NO build
```

## Running it yourself

Open `MenuOTP.xcodeproj` and pick your Personal Team under target ▸ Signing & Capabilities (`DEVELOPMENT_TEAM` is left empty on purpose). Then Run. Signing is required: the Vault lives in the data protection keychain, which needs the `keychain-access-groups` entitlement in `MenuOTP.entitlements`, so an unsigned build can't load the Vault (ADR-0001).
