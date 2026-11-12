# 09: Settings tab and clipboard clearing

**What to build:** the copied Code doesn't linger. After the configured delay (30s by default), the clipboard is cleared, but only if it still holds the Code MenuOTP copied, judged by the pasteboard change count. The Manage window gains a Settings tab with:
- a hotkey recorder for the global shortcut
- a launch-at-login toggle, on by default, via `SMAppService`
- the clipboard-clear delay

**Blocked by:** 03 (Keyboard flow and global hotkey)

**Status:** ready-for-agent

- [ ] The clipboard is cleared after the delay when it still holds the copied Code
- [ ] The clipboard is left alone if anything else was copied in the meantime
- [ ] The hotkey can be re-recorded in Settings and takes effect immediately
- [ ] Launch at login is on by default and the toggle registers or unregisters the app
- [ ] The clipboard-clear delay is configurable and remembered across launches
