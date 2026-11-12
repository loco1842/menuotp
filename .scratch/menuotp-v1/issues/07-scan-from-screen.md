# 07: Scan from screen

**What to build:** Add → Scan from screen closes the popover and lets me drag a region around a QR code on screen. The region is captured with ScreenCaptureKit and decoded with the QR decoder, and the review form opens pre-filled, the same as Paste URI. The first time, macOS asks for Screen Recording permission. If I deny it, I get a clear message explaining why scanning can't work.

**Blocked by:** 05 (Import QR images from files)

**Status:** ready-for-agent

- [ ] Scan from screen shows a drag-to-select overlay; Esc cancels
- [ ] A region containing an `otpauth://` QR opens the review form pre-filled
- [ ] A region with no QR, or a non-otpauth QR, shows a clear message
- [ ] A missing or denied Screen Recording permission is explained, with a way to open System Settings
