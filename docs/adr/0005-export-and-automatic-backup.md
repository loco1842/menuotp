# Plain-text Export and Automatic Backup

The user asked for a bulk export other authenticators can read, and for Backups that happen without them. Export… writes every Account's `otpauth://` URI, one per line, to a plain-text file, after the same owner authentication as revealing a Secret (ADR-0004). It is not encrypted, so the save panel says so and the file is made readable by the user only. Automatic Backup writes a normal encrypted Backup to a chosen folder about ten seconds after a change to the Vault, and at launch when the last one is over a day old, keeping the newest ten automatic ones and never touching manual Backups.

## Consequences

Automatic Backup has to run without asking, so its password is stored in the Keychain beside the Vault (`autoBackupPassword`, same keychain the Vault uses in that build). Anyone who can read the Vault item can read that password too, so it adds no new exposure on this Mac, but the Backups themselves are only as strong as that password once they leave it. Turning Automatic Backup off deletes the stored password; files already written stay. A change made just before quitting is backed up on the way out.
