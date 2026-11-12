# 03: Keyboard flow and global hotkey

**What to build:** I can do everything in the popover from the keyboard. Pressing ⌥⌘T from any app opens the popover with the filter field focused. Typing filters Accounts and selects the first match, ↑/↓ change the selection, Return copies the selected Code and closes the popover, and Esc closes it. The hotkey uses the `KeyboardShortcuts` package (the app's only third-party dependency) with ⌥⌘T as the default. Making it configurable is ticket 09.

**Blocked by:** 01 (Walking skeleton)

**Status:** ready-for-agent

- [ ] Vault filtering in MenuOTPCore matches Display Name, Issuer or Label, ignoring case, and keeps Vault order
- [ ] The filter field is focused whenever the popover opens
- [ ] The first match is selected automatically when the filter changes
- [ ] ↑/↓ move the selection and keep it scrolled into view
- [ ] Return copies the selected Code and closes the popover; Esc closes it
- [ ] ⌥⌘T opens the popover from any app
