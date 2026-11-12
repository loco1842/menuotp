# MenuOTP v1: a menubar TOTP app

Status: ready-for-agent

## Problem Statement

My TOTP Accounts live in Google Authenticator on my phone. Every time a site asks for a Code, I have to find my phone, unlock it, open the app, scroll to the right Account and type six digits into my Mac before they expire. I want my Codes where I already am, on the Mac, one keystroke away. I want to move my whole Google Authenticator collection over without retyping Secrets. And I don't want the app sending anything about which sites I use anywhere.

## Solution

MenuOTP is a personal macOS menubar app (macOS 14+, no Dock icon) that holds a Vault of TOTP Accounts in the local login Keychain.

- **Popover:** clicking the menubar icon, or pressing a global hotkey (⌥⌘T by default), opens a popover listing every Account with its live Code and a countdown. Typing filters the list, arrow keys move the selection, and Return or a click copies the Code to the clipboard. The clipboard is cleared again after 30 seconds.
- **Manage window:** a separate window where I add, edit, reorder and delete Accounts.
- **Adding and importing:**
  - paste an `otpauth://` URI
  - type an Account in manually
  - scan a QR code from a region of the screen
  - import QR images from files, including Google Authenticator export QRs
- **Backup:** I can save a password-encrypted Backup of the whole Vault and Import it again later.
- **No networking:** the app never touches the network.

## User Stories

### Seeing and copying Codes

1. As a user, I want a menubar icon that opens a popover, so that my Codes are one click away from anywhere.
2. As a user, I want the popover to list every Account in my chosen order, so that the ones I use most are where I expect them.
3. As a user, I want each row to show the Display Name if set, otherwise the Issuer, otherwise the Label, as its main line, so that I can name Accounts the way I think of them.
4. As a user, I want each row to show the Label as a second line whenever it differs from the main line, so that I can tell apart two Accounts at the same Issuer.
5. As a user, I want each row to show the current Code grouped as `123 456` (or `1234 5678` for 8 digits), so that I can read it at a glance.
6. As a user, I want one shared countdown ring in the popover header for the 30-second Period, so that I know how long the Codes on screen stay valid.
7. As a user, I want Accounts with a different Period, such as 60 seconds, to show their own small ring beside the Code, so that I'm not misled by the shared ring.
8. As a user, I want a Code to turn red in the last 5 seconds of its Period, so that I don't paste one that's about to expire.
9. As a user, I want Codes to update by themselves when a Period rolls over, so that what I see is always current.
10. As a user, I want clicking a row to copy its Code and close the popover, so that I can paste it right away.
11. As a user, I want the copied Code to have no space in it, so that it pastes cleanly into any field.
12. As a user, I want the clipboard cleared after 30 seconds if it still holds the Code I copied, so that the Code doesn't sit in my clipboard history.
13. As a user, I want the clipboard left alone if I copied something else since, so that MenuOTP never wipes my own content.
14. As a user, I want a small "open" button on a row that has a Link, shown on hover or selection, so that I can jump to the site the Code is for.
15. As a user, I want the Link to open in my default browser, so that I land in my normal logged-in session.
16. As a user, I want the menubar itself to show only a static icon, never a Code, so that nothing sensitive sits on screen permanently.

### Keyboard flow

17. As a user, I want a global hotkey, ⌥⌘T by default, that opens the popover from any app, so that I never have to reach for the mouse.
18. As a user, I want the filter field focused when the popover opens, so that I can start typing straight away.
19. As a user, I want typing to filter Accounts by Display Name, Issuer or Label, ignoring case, so that I can find one among dozens.
20. As a user, I want the first match selected automatically as I type, so that Return copies the obvious result.
21. As a user, I want ↑ and ↓ to move the selection, so that I can pick a different match without the mouse.
22. As a user, I want Return to copy the selected Code and close the popover, so that the whole flow is hotkey, type, Return.
23. As a user, I want Esc to close the popover, so that I can back out quickly.
24. As a user, I want to change the hotkey in Settings, so that I can avoid clashes with other apps.

### Empty state and Manage window

25. As a first-time user, I want the popover to say "No Accounts yet" with an Open Manage button when my Vault is empty, so that I know where to start.
26. As a user, I want a Manage… button and a Quit button at the bottom of the popover, so that I can reach management and exit the app.
27. As a user, I want a Manage window with an Accounts tab and a Settings tab, so that everything beyond copying Codes lives in one place.
28. As a user, I want the Accounts tab to list my Accounts in a sidebar, each with a letter icon, its main line and its Label, so that I can scan the whole Vault.
29. As a user, I want to drag Accounts in the sidebar to reorder them, so that the popover shows them in the order I want.
30. As a user, I want selecting an Account in the sidebar to show its edit form on the right, so that I can change it in place.

### Adding Accounts

31. As a user, I want an Add menu with Paste URI, Enter manually, Scan from screen and Import from files…, so that every way of adding an Account is in one place.
32. As a user, I want Paste URI to read an `otpauth://totp/…` URI from the clipboard and pre-fill the Account form, so that I can review it and add a Display Name or Link before saving.
33. As a user, I want Paste URI to open an empty form with a clear message when the clipboard holds no valid URI, so that I know what went wrong.
34. As a user, I want the Issuer taken from the URI's `issuer` parameter, falling back to the prefix of the label path, so that URIs from different sites all come out right.
35. As a user, I want Enter manually to give me a form with Display Name, Issuer, Label, Link and Secret, so that I can add Accounts that come as a typed key.
36. As a user, I want the Secret field to accept Base32 in any case and with spaces, so that I can paste keys exactly as sites show them.
37. As a user, I want the form to refuse a Secret that isn't valid Base32 and tell me why, so that I never save an Account that produces wrong Codes.
38. As a user, I want algorithm, digits and Period in a collapsed Advanced section, defaulting to SHA-1 / 6 / 30s, so that the common case stays simple.
39. As a user, I want Scan from screen to close the popover and let me drag a region around a QR code, so that I can add an Account from a site's setup page.
40. As a user, I want macOS to ask for Screen Recording permission the first time I scan, and a clear message if I deny it, so that I understand why scanning failed.
41. As a user, I want a scanned `otpauth://` QR to pre-fill the Account form the same way Paste URI does, so that I can still review it before saving.

### Importing from Google Authenticator and files

42. As a user moving off Google Authenticator, I want Import from files… to accept several QR images at once, so that I can import a multi-QR export in one go.
43. As a user, I want each image's QR to be recognised as an `otpauth://` URI or an `otpauth-migration://` export, so that one import action handles both.
44. As a user, I want every Account in a Google Authenticator export added with its Issuer, Label, Secret, algorithm, digits and Period intact, so that its Codes match the phone.
45. As a user, I want HOTP Accounts in an export skipped and listed by Issuer and Label in the import summary, so that I know what didn't come across.
46. As a user, I want unreadable images, or images without a QR, listed in the import summary, so that I can retake those screenshots.
47. As a user, I want an import summary saying how many Accounts were added, how many were skipped and why, and how many of the added ones are Duplicates, so that I can check the import before deleting anything from my phone.
48. As a user, I want Import to always add and never replace or merge, so that importing can never lose an Account I already have.
49. As a user, I want Import from files… to accept a Backup file as well, so that restoring uses the same flow.

### Duplicates

50. As a user, I want Accounts whose Secret matches another Account's to show a "Duplicate" badge in the sidebar and edit form, so that I can see which ones are safe to delete.
51. As a user, I want Accounts that only share an Issuer and Label (a re-enrolled site) not to be marked as Duplicates, so that the badge only ever means "same Codes".
52. As a user, I want each Account's added date shown in its edit form, so that I can tell the old copy from the new one.

### Editing and deleting

53. As a user, I want to edit an Account's Display Name, Issuer, Label and Link, so that I can tidy up names that came from imports.
54. As a user, I want the Secret shown masked and never editable, so that I can't corrupt an Account by accident.
55. As a user, I want the edit form to show the algorithm, digits and Period read-only, so that I can tell why an Account behaves differently.
56. As a user, I want clearing the Display Name to fall back to showing the Issuer, so that the field stays optional.
57. As a user, I want deleting an Account to ask for confirmation and warn that I lose its Codes, so that I don't delete one by accident.
58. As a user, I want edits, reordering and deletions saved immediately, so that there's no separate save step to forget.

### Backup

59. As a user, I want a Backup… button that saves the whole Vault to a password-encrypted file, so that losing this Mac doesn't lose my 2FA.
60. As a user, I want to enter the Backup password twice, with at least 8 characters, so that a typo can't lock me out of my own Backup.
61. As a user, I want a plain warning that a forgotten Backup password can't be recovered, so that I store it somewhere safe.
62. As a user, I want the Backup password never stored by the app, so that the Backup is only as exposed as my memory.
63. As a user, I want importing a Backup with the wrong password to fail with a clear message and change nothing, so that a mistake is harmless.
64. As a user, I want a Backup to keep Display Names, Links, added dates and order, so that a restore puts back exactly what I had.

### Settings and lifecycle

65. As a user, I want a Settings tab with the hotkey, launch at login and the clipboard-clear delay, so that I can tune the app.
66. As a user, I want MenuOTP to launch at login by default, so that my Codes are always available after a restart.
67. As a user, I want the app to have no Dock icon, so that it behaves like a menubar utility.
68. As a user, I want my Vault in the local login Keychain, not iCloud, so that my Secrets never leave this Mac unless I make a Backup.
69. As a privacy-conscious user, I want the app never to make a network request, so that nobody can learn which sites I use 2FA on.

## Implementation Decisions

### Project shape

- A native Swift app: SwiftUI `MenuBarExtra` in window style, minimum macOS 14, with `LSUIElement` set so there's no Dock icon.
- The bundle ID is `dev.loco.menuotp`, and the same value is used as the Keychain service name.
- Builds are signed with the developer's free Personal Team identity, not "Sign to Run Locally", so the code identity stays stable across rebuilds and Keychain access prompts stay rare (ADR-0001).
- The only third-party dependency is the `KeyboardShortcuts` Swift package for the configurable global hotkey. There's no third-party crypto, QR or protobuf library.

### The core module: the one test seam

All domain behaviour lives in a UI-free Swift module, **MenuOTPCore**. The app target depends on it. MenuOTPCore depends only on Foundation and CryptoKit.

Its public interface covers:

- **Account.** Fields:
  - Issuer, Label, Display Name and Link, all optional
  - Secret, as raw bytes
  - algorithm (SHA-1/SHA-256/SHA-512), digits (6 or 8) and Period (seconds)
  - added date
  - a stable identifier

  It also exposes:
  - **Main line:** Display Name, then Issuer, then Label.
  - **Second line:** the Label, when it differs from the main line.
  - **Duplicate** status, computed against the rest of the Vault by identical Secret.
- **Code generation.** Given an Account and a moment in time, it returns the Code and the seconds remaining in the Period. Time is always passed in; nothing inside the core reads the clock, which keeps it deterministic.
- **Vault.** An ordered set of Accounts. Operations:
  - add (always appends)
  - edit metadata (Issuer, Label, Display Name, Link only; the Secret, algorithm, digits and Period never change)
  - delete
  - move/reorder
  - filter by a query that matches Display Name, Issuer or Label, ignoring case

  Every change is saved through the store straight away.
- **VaultStore.** An adapter with load and save operations on one opaque blob. The core serialises the Vault to a versioned format (a JSON document with a format version) and hands the bytes to the store.
- **Import.**
  - Takes a list of payload strings (from QR decoding or the clipboard) or a Backup file with its password.
  - Returns a summary: Accounts added; entries skipped, each with a reason (HOTP not supported, unsupported URI, invalid Secret); and the count of added Accounts that are Duplicates.
  - Import only ever appends.
  - Draft parsing of a single `otpauth://` URI is also exposed on its own, for the Paste URI and Scan from screen form pre-fill.
- **otpauth-migration parsing.**
  - Decodes the `data` query parameter (URL-safe Base64, then a protobuf `MigrationPayload`).
  - Uses a small hand-written protobuf reader for just the fields used: secret, name, issuer, algorithm, digits and type.
  - Google Authenticator's enum values map to SHA-1/256/512 and to 6/8 digits.
  - HOTP and unknown types are skipped and reported.
- **Backup.**
  - **Encode** takes the Vault and a password and returns file bytes. **Decode** takes file bytes and a password and returns Accounts, or a wrong-password/corrupt error.
  - **File layout:**
    - a magic header and format version
    - the PBKDF2-HMAC-SHA256 salt and iteration count (600,000)
    - the AES-GCM sealed box (CryptoKit) holding the serialised Vault
  - The password rule (at least 8 characters, entered twice) is enforced in the UI, but the core rejects empty passwords.

### Adapters outside the core

- **Keychain store** implements the store as a single generic-password item: service `dev.loco.menuotp`, not synchronizable, accessible when unlocked, this device only (ADR-0001).
- **QR decoder** uses Vision to detect barcodes in an image and returns the payload strings. It feeds file imports and screen scanning.
- **Screen region capture**:
  - The popover closes and a drag-to-select overlay appears.
  - The selected region is captured with ScreenCaptureKit and passed to the QR decoder.
  - Screen Recording permission is requested on first use, and a denial is reported in the UI.
- **Clipboard** writes the Code without its space and remembers the pasteboard change count. After the configured delay (30s by default), it clears the clipboard only if the change count hasn't moved.
- **Launch at login** uses `SMAppService.mainApp` and is on by default.

### UI: the chosen prototype variants

The prototype is on branch `prototype/menubar-ui`. Its README records the verdict.

- **Popover: variant A, "Classic list".** 340×480.
  - **Header:** the filter field (focused on open) with the shared 30s ring to its right.
  - **Rows:** a scrolling list. Each row has the main line (medium weight) and second line (caption, secondary) on the left, and the Code in large monospaced type on the right. A small ring appears beside the Code only when the Period isn't 30s, and the Link button shows on hover or selection. The selected row is highlighted.
  - **Footer:** Manage… and Quit.
  - **Keyboard:** ↑/↓ move the selection, Return copies, Esc closes. The first match is auto-selected whenever the filter changes.
- **Manage window: variant A, "Sidebar + detail".**
  - **Tabs:** Accounts and Settings.
  - **Toolbar:** the Add menu and Backup….
  - **Sidebar:** the Account list with letter icon, main line, second line and Duplicate badge, with drag to reorder.
  - **Detail form:**
    - Display Name, with the Issuer as placeholder
    - Issuer, Label and Link
    - Secret shown masked and read-only
    - Parameters shown read-only
    - Added date with the Duplicate badge
    - Delete Account… with a confirmation dialog
  - **Add/review form:** a sheet with Display Name, Issuer, Label, Link, Secret (Base32 with live validation), and a collapsed Advanced section (algorithm, digits, Period).
- **Letter icon:** a coloured rounded square with the first letter of the main line. It's generated locally, never fetched (ADR-0002).

### Non-negotiables

- There's no networking anywhere in the app (ADR-0002). The Link is only ever handed to the default browser.
- The Secret is never shown in clear text in the UI and never written anywhere except the Keychain item and an encrypted Backup.

## Testing Decisions

- **What makes a good test:**
  - Tests exercise MenuOTPCore only through its public interface, with an in-memory VaultStore and an explicit time.
  - They assert on what a user could observe: Codes, ordering, import summaries, round-trip results and errors.
  - They don't assert on internal structure, the serialisation layout, or private helpers.
  - A test should survive a rewrite of the internals.
- **Modules under test:** MenuOTPCore, covering:
  - **Code generation:**
    - the RFC 6238 test vectors for SHA-1, SHA-256 and SHA-512 at 8 digits, at the RFC's timestamps
    - 6-digit truncation
    - seconds remaining for 30s and 60s Periods
  - **otpauth URI parsing:**
    - Issuer from the `issuer` parameter versus the label prefix
    - percent-encoded labels
    - lowercase and space-separated Base32
    - missing or invalid Secret
    - `hotp` URIs rejected
    - default parameters
  - **otpauth-migration parsing:**
    - a fixture payload built from a known export, with mixed algorithms, digits, and an HOTP entry that must be skipped and reported
    - a multi-part export imported as several payloads
  - **Vault:**
    - add appends and records the added date
    - edit can't change the Secret
    - delete and move
    - filtering
    - Duplicate status for identical Secrets versus same Issuer+Label with different Secrets
    - persistence: a fresh Vault loaded from the same in-memory store equals the old one
  - **Import:**
    - always appends
    - the summary counts added, skipped (with reasons) and Duplicates
    - importing the same payload twice yields Duplicates, not a no-op
  - **Backup:**
    - the round trip keeps every field and the order
    - a wrong password errors and leaves the Vault untouched
    - corrupt or truncated files error
    - files with an unknown version are rejected
- **Adapters:**
  - The Vision QR decoder gets at most one test against a committed fixture QR image.
  - The Keychain store, screen capture, clipboard clearing, hotkey and launch at login are checked by running the app by hand.
- **Prior art:** there are no existing tests in the repo. This spec establishes the pattern: XCTest or Swift Testing against MenuOTPCore, with an in-memory store fake and fixed dates.

## Out of Scope

- HOTP (counter-based) Accounts, Steam Guard and other non-standard OTP variants
- Touch ID or password gating before showing Codes
- iCloud Keychain sync or any other sync
- Favicon fetching, update checks, telemetry, or any network access at all
- Webcam or Continuity Camera QR scanning
- Exporting to plain-text `otpauth://` URIs or showing export QR codes
- Showing the next Code ahead of time
- Editing an existing Account's Secret or generation parameters
- App Store distribution, notarisation, and distribution to anyone else
- Automatic deduplication or merging on Import
- Importing other apps' encrypted formats (Aegis, 2FAS, Authy)

## Further Notes

- **Migration advice:** don't remove anything from Google Authenticator until the import summary has been checked against the phone, Codes have been compared on a few Accounts, and a Backup has been saved.
- **Vocabulary** follows `GLOSSARY.md`: Account, Issuer, Label, Display Name, Link, Secret, Code, Period, Vault, Duplicate, Import, Backup.
- **Related ADRs:** ADR-0001 (the Vault is one Keychain item) and ADR-0002 (no networking).
- **UI prototype:** branch `prototype/menubar-ui`, verdict in its README.
