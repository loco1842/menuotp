# 06: Google Authenticator export import

**What to build:** I can move my whole Google Authenticator collection over. I screenshot each QR from GA's export on my phone, AirDrop the images to the Mac, and pick them all in Import from files…. Every TOTP Account in the export is added with its Issuer, Label, Secret, algorithm, digits and Period intact. HOTP entries are skipped and named in the summary.

MenuOTPCore gains `otpauth-migration://` parsing. It decodes the URL-safe Base64 `data` parameter, then reads the protobuf `MigrationPayload` with a small hand-written reader (no third-party dependency), taking only secret, name, issuer, algorithm, digits and type.

**Blocked by:** 05 (Import QR images from files)

**Status:** ready-for-agent

- [ ] A fixture migration payload with mixed algorithms and digits imports every TOTP entry with correct parameters, and its Codes match known values
- [ ] HOTP and unknown-type entries are skipped and reported by Issuer and Label
- [ ] A multi-part export (several QR images) imports in a single Import
- [ ] A malformed migration payload is reported as skipped without aborting the rest of the Import
