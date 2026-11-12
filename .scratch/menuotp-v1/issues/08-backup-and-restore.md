# 08: Backup and restore

**What to build:** Backup… in the Manage window toolbar saves the whole Vault to a password-encrypted file. I enter the password twice (at least 8 characters) and see a plain warning that a forgotten password can't be recovered. The app never stores the password. Picking a Backup file in Import from files… asks for its password and adds its Accounts through the usual append-only Import, keeping Display Names, Links, added dates and order.

MenuOTPCore gains Backup encode and decode:
- a magic header and format version
- PBKDF2-HMAC-SHA256 with a random salt and 600,000 iterations
- an AES-GCM sealed box via CryptoKit
- no third-party crypto

**Blocked by:** 05 (Import QR images from files)

**Status:** ready-for-agent

- [ ] A Backup round trip preserves every Account field and the order
- [ ] A wrong password fails with a clear error and leaves the Vault unchanged
- [ ] Corrupt or truncated files and unknown format versions are rejected
- [ ] Empty passwords are rejected by the core
- [ ] The Backup sheet requires matching passwords of at least 8 characters and shows the unrecoverable-password warning
- [ ] Importing a Backup appends its Accounts (Duplicates included) and shows the import summary
