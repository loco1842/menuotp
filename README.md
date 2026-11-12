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

Open `MenuOTP.xcodeproj` and pick your Personal Team under target ▸ Signing & Capabilities (`DEVELOPMENT_TEAM` is left empty on purpose). Then Run. Signed (a free Apple ID works), the Vault lives in the data protection keychain via the `keychain-access-groups` entitlement in `MenuOTP.entitlements`. Without an Apple ID, build ad-hoc signed and the Vault falls back to the login keychain (ADR-0001):

```bash
xcodebuild -project MenuOTP.xcodeproj -scheme MenuOTP -derivedDataPath DerivedData CODE_SIGN_IDENTITY=- CODE_SIGN_STYLE=Manual DEVELOPMENT_TEAM= CODE_SIGN_ENTITLEMENTS= build
open DerivedData/Build/Products/Debug/MenuOTP.app
```
