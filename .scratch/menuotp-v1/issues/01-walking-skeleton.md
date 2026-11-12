# 01: Walking skeleton: add an Account by hand and copy its Code from the menubar

**What to build:** the thinnest working MenuOTP, from setup to the menubar. I can open the Manage window, add an Account by typing its Issuer, Label, Secret and optional Display Name and Link, and see it in the menubar popover with a live Code and countdown. Clicking the row copies the Code. The Account is still there after I quit and relaunch the app.

This ticket sets up:
- The Xcode app:
  - bundle ID `dev.loco.menuotp`, macOS 14 minimum, `LSUIElement` (no Dock icon)
  - signed with the Personal Team identity
- The UI-free **MenuOTPCore** module, the one test seam:
  - Account
  - Code generation, with time passed in
  - the Vault, saved through a VaultStore as a versioned blob
- The Keychain-backed VaultStore (ADR-0001) and an in-memory store for tests.

The popover follows prototype variant A (branch `prototype/menubar-ui`). The Manage window follows variant A, but this ticket only needs the Accounts tab with its sidebar list and an Add menu containing **Enter manually**.

**Blocked by:** None (can start immediately)

**Status:** resolved

- [x] Code generation passes the RFC 6238 test vectors (SHA-1/SHA-256/SHA-512, 8 digits) and 6-digit truncation, and reports seconds remaining for 30s and 60s Periods
- [x] Adding Accounts to the Vault appends them in order with an added date; a new Vault loaded from the same in-memory store equals the old one
- [x] Main line is Display Name, then Issuer, then Label; the second line is the Label when it differs from the main line
- [ ] Vault is stored as one non-synchronizable Keychain item (service `dev.loco.menuotp`, this device only) and survives relaunch
- [ ] Popover (340×480) shows each Account's main line, second line and Code grouped as `123 456` / `1234 5678`
- [ ] Popover header shows one shared 30s countdown ring; Accounts with another Period show their own small ring
- [ ] Codes update when the Period rolls over and turn red in the last 5 seconds
- [ ] Clicking a row copies the Code without the space and closes the popover
- [ ] Rows with a Link show an open button on hover or selection, which opens the Link in the default browser
- [ ] An empty Vault shows "No Accounts yet" with an Open Manage button; the footer has Manage… and Quit
- [ ] The Enter manually form has Display Name, Issuer, Label, Link and Secret, with Advanced (algorithm, digits, Period) collapsed and defaulting to SHA-1 / 6 / 30s
- [x] The Secret field accepts Base32 in any case and with spaces, and refuses invalid Base32 with an explanation
- [x] The app makes no network requests (ADR-0002)

## Comments

Implemented on integration branch `menuotp-v1` (merge `e8941d0`; code-review fixes merged in `41278b9`). Ticked boxes are verified by `swift test --package-path MenuOTPKit` or the build; unticked boxes are built but need checking by hand in the signed app.

**Manual checks:** Personal Team signing; Vault survives quit/relaunch; popover 340x480 layout, shared + per-Period rings, live roll-over and red last 5s; click copies without space and closes; Link button on hover opens browser; empty state + footer; Enter manually form. No-network verified by grepping app, package and KeyboardShortcuts sources for URLSession/NWConnection/URLRequest/CFNetwork (clean).
