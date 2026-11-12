# 05: Import QR images from files

**What to build:** Add → Import from files… lets me pick several images at once. Each image's QR codes are decoded, and every `otpauth://` URI found is added to the Vault. Afterwards an import summary shows how many Accounts were added, what was skipped and why (an unreadable image, no QR, an unsupported or invalid URI), and how many of the added Accounts are Duplicates.

This ticket adds:
- **Import in MenuOTPCore:** takes payload strings and returns a summary, and only ever appends.
- **A Vision QR decoder adapter:** takes an image and returns payload strings.

**Blocked by:** 02 (Paste URI)

**Status:** ready-for-agent

- [ ] Import only ever appends; it never replaces or merges existing Accounts
- [ ] Importing the same payload twice yields two Accounts, both marked as Duplicates
- [ ] The summary counts added Accounts, lists skipped entries with reasons, and counts Duplicates among the added
- [ ] The QR decoder returns the payload of a committed fixture QR image (the one adapter test)
- [ ] Import from files… allows multiple selection; images with no readable QR are listed as skipped
- [ ] The import summary is shown after every Import
