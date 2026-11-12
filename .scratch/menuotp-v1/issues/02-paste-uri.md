# 02: Paste URI

**What to build:** in the Manage window, Add → Paste URI reads an `otpauth://totp/…` URI from the clipboard and opens the review form pre-filled with it. I can then add a Display Name or Link and save. If the clipboard has no valid URI, the form opens empty and tells me why. URI parsing lives in MenuOTPCore as a draft-Account parser that Scan from screen and file Import will reuse.

**Blocked by:** 01 (Walking skeleton)

**Status:** resolved

- [x] Issuer is taken from the `issuer` parameter, falling back to the label path's prefix; the Label is the rest of the path, percent-decoded
- [x] `secret`, `algorithm`, `digits` and `period` are read, with defaults SHA-1 / 6 / 30s when missing
- [x] Lowercase and space-separated Base32 Secrets are accepted; a missing or invalid Secret is an error
- [x] `otpauth://hotp/…` and non-otpauth strings are rejected with a reason
- [ ] Paste URI pre-fills the review form and never saves without confirmation
- [ ] An invalid or non-URI clipboard opens an empty form with a clear message

## Comments

Implemented on integration branch `menuotp-v1` (merge `70ac3f5`; code-review fixes merged in `41278b9`). Ticked boxes are verified by `swift test --package-path MenuOTPKit` or the build; unticked boxes are built but need checking by hand in the signed app.

**Manual checks:** Paste URI pre-fills the review form and saves only on confirm; invalid clipboard opens empty form with notice.
