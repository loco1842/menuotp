# The Vault is a single Keychain item

The whole Vault (every Account's Secret, Issuer, Label, Display Name, Link, added date and ordering) is serialized and stored as one generic-password item in the local, non-synchronizable login Keychain, rather than one Keychain item per Account. This keeps ordering and metadata atomic with the Secrets, avoids a separate metadata file that could drift out of sync, and, because this is a personal build that is not distributed, means a code-identity change triggers at most one Keychain access prompt instead of one per Account. Builds are signed with a stable Personal Team identity to keep those prompts rare.

## Consequences

Every read or write loads and rewrites the entire Vault; at personal scale (tens of Accounts) this is negligible. Moving to per-Account items later would need a migration of the stored format.
