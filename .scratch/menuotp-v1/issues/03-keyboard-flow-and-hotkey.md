# 03: Keyboard flow and global hotkey

**What to build:** I can do everything in the popover from the keyboard. Pressing ⌥⌘T from any app opens the popover with the filter field focused. Typing filters Accounts and selects the first match, ↑/↓ change the selection, Return copies the selected Code and closes the popover, and Esc closes it. The hotkey uses the `KeyboardShortcuts` package (the app's only third-party dependency) with ⌥⌘T as the default. Making it configurable is ticket 09.

**Blocked by:** 01 (Walking skeleton)

**Status:** resolved

- [x] Vault filtering in MenuOTPCore matches Display Name, Issuer or Label, ignoring case, and keeps Vault order
- [ ] The filter field is focused whenever the popover opens
- [ ] The first match is selected automatically when the filter changes
- [ ] ↑/↓ move the selection and keep it scrolled into view
- [ ] Return copies the selected Code and closes the popover; Esc closes it
- [ ] ⌥⌘T opens the popover from any app

## Comments

Implemented on integration branch `menuotp-v1` (merge `58fc497`; code-review fixes merged in `41278b9`). Ticked boxes are verified by `swift test --package-path MenuOTPKit` or the build; unticked boxes are built but need checking by hand in the signed app.

**Manual checks:** Filter focused on every open; first match auto-selected; up/down move and scroll; Return copies and closes; Esc closes; Option-Cmd-T opens the popover from another app.
