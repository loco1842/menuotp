# 09: Settings tab and clipboard clearing

**What to build:** the copied Code doesn't linger. After the configured delay (30s by default), the clipboard is cleared, but only if it still holds the Code MenuOTP copied, judged by the pasteboard change count. The Manage window gains a Settings tab with:
- a hotkey recorder for the global shortcut
- a launch-at-login toggle, on by default, via `SMAppService`
- the clipboard-clear delay

**Blocked by:** 03 (Keyboard flow and global hotkey)

**Status:** resolved

- [x] The clipboard is cleared after the delay when it still holds the copied Code
- [x] The clipboard is left alone if anything else was copied in the meantime
- [ ] The hotkey can be re-recorded in Settings and takes effect immediately
- [ ] Launch at login is on by default and the toggle registers or unregisters the app
- [x] The clipboard-clear delay is configurable and remembered across launches

## Comments

Implemented on integration branch `menuotp-v1` (merge `aaa7135`; code-review fixes merged in `41278b9`). Ticked boxes are verified by `swift test --package-path MenuOTPKit` or the build; unticked boxes are built but need checking by hand in the signed app.

**Manual checks:** Clearing on the real NSPasteboard (policy tested with a fake); hotkey re-record takes effect immediately; SMAppService register/unregister on a signed build (first-launch policy tested); Cmd-comma opens Settings tab.
