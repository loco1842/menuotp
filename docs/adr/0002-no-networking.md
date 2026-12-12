# The app makes no network requests

The app never touches the network: no favicon fetching for Links, no sync, no telemetry, and no update checks except the updater's (ADR-0007). The set of sites where someone holds 2FA Accounts is sensitive, and any request (even a favicon fetch) leaks it and adds an attack surface to an app that holds Secrets. Moving Accounts between Macs is done with an encrypted Backup file instead of sync.

The one exception is the update check and download (ADR-0007), which sends nothing about the Vault and can be limited to checks the user asks for.
