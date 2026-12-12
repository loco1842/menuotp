# macos-totp

A personal macOS menubar app that stores TOTP credentials and shows their current one-time codes.

## Language

**Account**:
One stored TOTP credential: an Issuer, a Label, a Secret, its generation parameters, and optional Display Name and Link.
_Avoid_: Token, entry, key, item

**Issuer**:
The service that issued the Account's Secret, e.g. "GitHub".
_Avoid_: Provider, service, site

**Label**:
The identity at the Issuer the Account belongs to, typically a username or email.
_Avoid_: Username, account name

**Display Name**:
An optional user-chosen name for the Account, shown in place of the Issuer when set.
_Avoid_: Nickname, alias, title

**Link**:
An optional URL of the website where the Account's Codes are used.
_Avoid_: URL, website, homepage

**Secret**:
The shared key from which an Account's Codes are derived.
_Avoid_: Seed, key, token

**Code**:
The 6- or 8-digit one-time number an Account produces for the current Period.
_Avoid_: Token, OTP, password, PIN

**Period**:
The length of time, usually 30 seconds, for which a single Code is valid.
_Avoid_: Interval, step, window

**Folder**:
A named group of Accounts inside the Vault, such as Work or Personal. An Account is in at most one Folder.
_Avoid_: Group, category, tag, separate vault

**Vault**:
Every Account the app holds, together with their order, kept as a single unit.
_Avoid_: Collection, store, database, keychain

**Duplicate**:
An Account whose Secret is identical to another Account's Secret in the Vault.
_Avoid_: Copy, clone

**Import**:
Adding Accounts to the Vault from an outside source (a URI, a QR code, a Google Authenticator export, or a Backup), always adding and never replacing.
_Avoid_: Restore, sync, merge

**Backup**:
A password-encrypted file containing an entire Vault, which can be brought back in through Import.
_Avoid_: Export file, archive, dump
