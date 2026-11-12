# 07: Scan from screen

**What to build:** Add → Scan from screen closes the popover and lets me drag a region around a QR code on screen. The region is captured with ScreenCaptureKit and decoded with the QR decoder, and the review form opens pre-filled, the same as Paste URI. The first time, macOS asks for Screen Recording permission. If I deny it, I get a clear message explaining why scanning can't work.

**Blocked by:** 05 (Import QR images from files)

**Status:** resolved

- [ ] Scan from screen shows a drag-to-select overlay; Esc cancels
- [ ] A region containing an `otpauth://` QR opens the review form pre-filled
- [ ] A region with no QR, or a non-otpauth QR, shows a clear message
- [ ] A missing or denied Screen Recording permission is explained, with a way to open System Settings

## Comments

Implemented on integration branch `menuotp-v1` (merge `2e48c6f`; code-review fixes merged in `41278b9`). Ticked boxes are verified by `swift test --package-path MenuOTPKit` or the build; unticked boxes are built but need checking by hand in the signed app.

**Manual checks:** Overlay with Esc cancel; otpauth QR region opens pre-filled form; no-QR / non-otpauth QR shows message (parse step is unit-tested in ScreenScanTests); Screen Recording permission flow and System Settings link.
