# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

MenuOTP is a personal macOS 14+ menubar TOTP app (no Dock icon, `LSUIElement`, bundle id `dev.loco.menuotp`). See `AGENTS.md` for where issues/specs, triage labels and domain docs live.

## Commands

Both gates must pass before a change lands:

```bash
# Core + adapter tests (Swift Testing)
swift test --package-path MenuOTPKit

# A single suite or test
swift test --package-path MenuOTPKit --filter QuickCodeTests

# App build (unsigned, repo-local DerivedData/, which is gitignored)
xcodebuild -project MenuOTP.xcodeproj -scheme MenuOTP -derivedDataPath DerivedData CODE_SIGNING_ALLOWED=NO build
```

To run without a signing team, build ad-hoc signed and open it (the Vault then falls back to the login keychain, see ADR-0001):

```bash
xcodebuild -project MenuOTP.xcodeproj -scheme MenuOTP -derivedDataPath DerivedData CODE_SIGN_IDENTITY=- CODE_SIGN_STYLE=Manual DEVELOPMENT_TEAM= CODE_SIGN_ENTITLEMENTS= build
open DerivedData/Build/Products/Debug/MenuOTP.app
```

`DEVELOPMENT_TEAM` is empty on purpose; a Personal Team build uses the data protection keychain via `keychain-access-groups` in `MenuOTP.entitlements`. The owner runs an installed copy at `~/Applications/MenuOTP.app`.

To release, push a version tag, newer than `MARKETING_VERSION` (`git tag v1.1.0 && git push origin v1.1.0`). `.github/workflows/release.yml` runs `scripts/package-release.sh <version>`, which builds a universal, ad-hoc signed app and puts `MenuOTP-<version>.dmg`, `.zip` and `SHA256SUMS.txt` in `dist/`. It then publishes them as a GitHub release, which the in-app updater installs from (ADR-0007).

The editor may show "No such module MenuOTPCore": a SourceKit indexing glitch, not a build error. Trust the two gates.

## Architecture

Two halves, split so all logic is testable without AppKit:

- **`MenuOTPKit/` (local Swift package)**
  - `MenuOTPCore`: all domain logic. Foundation + CryptoKit only (plus CommonCrypto for PBKDF2/AES and Compression for zip inflating). **It never reads the clock**: every time-dependent API takes a `Date`, and tests pass explicit dates. Persistence goes through the `VaultStore` protocol (an opaque blob; the core owns the format), and tests use `InMemoryVaultStore`. New behaviour belongs here, test-first, with the app layer kept thin.
  - `MenuOTPAdapters`: platform glue: `KeychainVaultStore` (data protection keychain, with `MigratingVaultStore` moving an older login-keychain item across), global hotkey, Vision QR decoding, ScreenCaptureKit region capture, pasteboard, login item.
  - `KeyboardShortcuts` (sindresorhus) is the **only** third-party dependency; don't add others (ADR-0003 rejected one for this reason).
- **`MenuOTP/` (app target)**: a synchronized group, so new files need no `.pbxproj` edit.
  - `App/AppModel`: the `@MainActor @Observable` single source of truth. It owns the `Vault` and funnels every write through `mutateVault`, which saves and then fires `onVaultChange` (Automatic Backup listens). If the Vault fails to load, `loadError` is set and all writes are refused, so a stored Vault is never overwritten.
  - `App/AppDelegate`: wires `StatusItemController` (our own `NSStatusItem` + `NSPopover`, not `MenuBarExtra`, so the hotkey can open it: ADR-0003), `ManageWindowController` and `AutoBackupController`. The SwiftUI `Settings` scene is an empty placeholder; ⌘, routes to the Manage window's Settings tab.
  - `Popover/`: the menubar popover (filter, keyboard selection, copy). `Manage/`: the Manage window (Accounts tab with Mail-style Folder / list / detail columns, Quick Code tab, Settings tab, import/export/backup sheets). `Shared/`: views and helpers used by both, including `Clipboard` (auto-clear only if the clipboard still holds our value) and `OwnerAuthentication` (LocalAuthentication gate).

## Constraints from the ADRs (`docs/adr/`)

- The whole Vault, Folders included, is **one Keychain item** (ADR-0001, ADR-0006). Every write rewrites the whole blob, and format changes must keep older Vaults and Backups loading.
- **No network requests** (ADR-0002): no favicons, sync or telemetry. The single exception is the updater (ADR-0007): it asks GitHub's API for `loco1842/menuotp`'s latest release (daily while the setting is on, or when asked) and downloads it only when the user installs. Never add another.
- Showing or exporting a Secret in clear requires owner authentication first (ADR-0004, ADR-0005). Anything copied (Codes, Secrets) goes through the same clipboard clearing.
- Import always adds and never replaces.

If a change would contradict an ADR, say so explicitly rather than silently overriding it.

## Vocabulary

Use the terms in `GLOSSARY.md` in code, tests, commits and UI copy: Account, Issuer, Label, Display Name, Link, Secret, Code, Period, Folder, Vault, Duplicate, Import, Backup. Avoid the synonyms it lists (e.g. never "token", "OTP" or "seed").
