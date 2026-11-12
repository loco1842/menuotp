# The Vault is a single Keychain item

The whole Vault (every Account's Secret, Issuer, Label, Display Name, Link, added date and ordering) is serialized and stored as one generic-password item in the local, non-synchronizable login Keychain, rather than one Keychain item per Account. This keeps ordering and metadata atomic with the Secrets, avoids a separate metadata file that could drift out of sync, and, because this is a personal build that is not distributed, means a code-identity change triggers at most one Keychain access prompt instead of one per Account. Builds are signed with a stable Personal Team identity to keep those prompts rare.

## Consequences

Every read or write loads and rewrites the entire Vault; at personal scale (tens of Accounts) this is negligible. Moving to per-Account items later would need a migration of the stored format.

The item lives in the data protection keychain (`kSecUseDataProtectionKeychain`), not the file-based login keychain that `SecItem` uses by default on macOS (Apple TN3137). Only there is `kSecAttrAccessibleWhenUnlockedThisDeviceOnly` enforced, so the Vault is readable only while the Mac is unlocked and is never carried to another Mac by Time Machine or Migration Assistant; an encrypted Backup is the only way to move it. That keychain needs the `keychain-access-groups` entitlement (`MenuOTP.entitlements`), so only a build signed with the Personal Team (a free Apple ID is enough) can use it. An unsigned or ad-hoc-signed build gets `errSecMissingEntitlement` and keeps the Vault in the login keychain instead, where "this device only" isn't enforced and each rebuild may trigger a Keychain access prompt; signing the app later moves that Vault across.

Builds before this change kept the item in the login keychain. On first load the app copies it into the data protection keychain and only then deletes the old item, so an interrupted move loses nothing and is retried on the next launch.
