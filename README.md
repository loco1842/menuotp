<h1 align="center">MenuOTP</h1>

<p align="center">
  <b>Your 2FA Codes in the menu bar. Press <kbd>⌥</kbd><kbd>⌘</kbd><kbd>T</kbd>, click an Account, and its Code is on your clipboard.</b>
</p>

<p align="center">
  A native macOS authenticator that keeps its Secrets in your Keychain, stays off the network, and never shows a Secret without Touch ID.
</p>

<p align="center">
  <img src="docs/demo/demo.gif" width="860" alt="MenuOTP demo: the menu bar popover with Codes, Folders and the filter, then the Manage window's Accounts, Quick Code and Settings tabs">
  <br>
  <sub><a href="docs/demo/demo.mp4">Watch the demo in full quality (MP4)</a> · every Account in it is made up</sub>
</p>

---

## Why

Two-factor Codes usually live on your phone, so every sign-in means finding it, unlocking it, opening an app and typing six digits by hand. MenuOTP puts them where you already are: one shortcut from any app, one click to copy, and the clipboard clears itself a few seconds later.

It's deliberately small. It holds TOTP Accounts and nothing else, it keeps them in one Keychain item, and it never talks to the network except to check for its own updates.

## Features

### The popover: one shortcut, from any app

- Press **⌥⌘T** (changeable in Settings) or click the menu bar icon. The icon is a countdown ring for the current 30-second Period.
- Every Account with its current Code, in big monospaced digits.
- Click an Account, press **Return** on the selected one, or press **⌘1–⌘9**, and its Code is copied. The popover closes and a small "Copied" bubble shows under the icon.
- **The clipboard clears itself** after 30 seconds (5–120, in Settings), but only if it still holds that Code.
- Type to filter by Issuer, Label or Display Name. **↑ ↓** move the selection and **Esc** closes.
- **Folders** such as Work, Personal and Testing are one-click chips at the top. The popover remembers the one you picked.
- Drag Accounts to reorder them. A ⚡ button opens Quick Code.

### The Manage window

- **Accounts**: three columns, Mail-style. Folders on the left (All Accounts, each Folder, No Folder, with counts), the Accounts in the middle with a filter (**⌘F**), and the selected Account's details on the right.
- Create, rename and delete Folders. Drag Accounts onto a Folder, or right-click › Move to Folder. A Folder's own menu has **Add new from URI…**, which files the new Account in it.
- Edit the Issuer, Label, Display Name and Link. Duplicates (the same Secret twice) are flagged.
- **Reveal a Secret** with the eye button after Touch ID or your password. It shows the Secret, a QR code to move the Account to another app, and copy buttons for the Secret or its `otpauth://` link. It hides itself again after 60 seconds.
- **Quick Code**: paste a Secret or an `otpauth://` link and get its Code at once, with nothing saved.

### Adding Accounts

| From | How |
|---|---|
| An `otpauth://` link | **Paste URI…** |
| A QR code on screen | **Scan from screen**: drag a box around it |
| The Secret itself | **Enter manually…**, with algorithm, digits and Period |
| Files | **Import from files…**: QR images, Google Authenticator exports (`otpauth-migration://`), MenuOTP Backups, and MenuOTP's own Export Secrets JSON or its zip |

Importing always adds and never replaces anything.

### Backups that stay yours

- **Encrypted Backup**: the whole Vault, Folders included, in a password-protected file.
- **Automatic Backup**: after each change and at least daily, into a folder you choose, keeping the newest 10. Its password is kept in the Keychain.
- **Export Secrets**: every Account as JSON (Secret, `otpauth://` link, Folder and more) inside an AES-256 password-protected zip. It asks for Touch ID first.

### Private by design

- 100% native Swift, SwiftUI and AppKit. One third-party package ([KeyboardShortcuts](https://github.com/sindresorhus/KeyboardShortcuts), for the global shortcut).
- The whole Vault is **one Keychain item**. There's no database file, sync or account.
- **No network**: no favicons, telemetry or sync. The one exception is the update check below, which sends nothing about your Accounts and can be turned off.

## Requirements

- macOS 14 (Sonoma) or later, on Apple silicon or Intel
- Xcode 26 or later, only to build from source

## Install

### Download

1. Get the latest `MenuOTP-x.y.z.dmg` from the [Releases page](https://github.com/loco1842/menuotp/releases/latest).
2. Open it and drag **MenuOTP** to **Applications**.
3. MenuOTP isn't signed with an Apple Developer ID, so macOS quarantines it and refuses to open it ("can't be opened" / "is damaged"). Clear the quarantine flag once:

   ```bash
   xattr -d com.apple.quarantine /Applications/MenuOTP.app
   ```

4. Open it. MenuOTP lives in the menu bar, with no Dock icon, and starts at login (you can turn that off in Settings).

### Updates

MenuOTP checks GitHub for a newer release a few seconds after launch and once a day. **Check for Updates…** in the menu bar icon's right-click menu (or **Check Now** in Settings › Updates) checks right away. When there's a newer release, MenuOTP shows its notes. **Install and Relaunch** downloads it, checks it against the release's SHA-256 checksum and the app's identity, replaces the app and opens the new one, with no `xattr` needed. Your Vault isn't touched. Turn the daily check off in **Settings › Updates**.

The app is ad-hoc signed, so after an update macOS may ask once to let MenuOTP use its Keychain items. Choose **Always Allow**.

### Build from source

```bash
git clone https://github.com/loco1842/menuotp.git
cd menuotp
xcodebuild -project MenuOTP.xcodeproj -scheme MenuOTP -derivedDataPath DerivedData \
  CODE_SIGN_IDENTITY=- CODE_SIGN_STYLE=Manual DEVELOPMENT_TEAM= CODE_SIGN_ENTITLEMENTS= build
open DerivedData/Build/Products/Debug/MenuOTP.app
```

An ad-hoc build keeps the Vault in the login keychain. Build with your own (free) Apple ID team in Xcode, under target › Signing & Capabilities, and it uses the data protection keychain instead (see [ADR-0001](docs/adr/0001-vault-as-single-keychain-item.md)). A build of your own isn't quarantined, so it needs no `xattr`.

### Screen Recording permission

**Scan from screen** needs Screen Recording (System Settings › Privacy & Security › Screen & System Audio Recording). macOS asks the first time you use it. Nothing else needs a permission.

## Usage

| | |
|---|---|
| **⌥⌘T** | Open the popover from any app (changeable in Settings) |
| Click the menu bar icon | Open or close the popover |
| Right-click the menu bar icon | Manage…, Quick Code…, Check for Updates…, Quit |
| Click an Account / **Return** / **⌘1–⌘9** | Copy its Code |
| Type, **↑ ↓**, **Esc** | Filter, move the selection, close |
| **⌘F** | Manage window: filter the Accounts |
| **⌘,** | Open Settings in the Manage window |

## Project layout

```
MenuOTPKit/Sources/MenuOTPCore       Domain logic: Accounts, Codes, Vault, Folders, Backups, Import, updates (no UI, never reads the clock)
MenuOTPKit/Sources/MenuOTPAdapters   Keychain store, global shortcut, QR decoding, screen capture, login item
MenuOTPKit/Tests/                    Swift Testing suites for both
MenuOTP/                             The app: popover, Manage window, Settings, updater
docs/adr/                            Architecture decisions
GLOSSARY.md                          What Account, Issuer, Secret, Code, Folder, Vault… mean here
scripts/                             Release packaging and the README demo
```

## Contributing

Issues and pull requests are welcome. Both gates must pass:

```bash
swift test --package-path MenuOTPKit
xcodebuild -project MenuOTP.xcodeproj -scheme MenuOTP -derivedDataPath DerivedData CODE_SIGNING_ALLOWED=NO build
```

New behaviour belongs in `MenuOTPCore`, test-first. Use the terms in [GLOSSARY.md](GLOSSARY.md) and read [`docs/adr/`](docs/adr) before changing how Secrets are stored, shown or sent anywhere. `scripts/make-demo.sh` re-records the demo with made-up Accounts.

## License

[Apache License 2.0](LICENSE) © Loocoo. See [NOTICE](NOTICE).
