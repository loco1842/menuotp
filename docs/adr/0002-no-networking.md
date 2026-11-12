# The app makes no network requests

The app never touches the network: no favicon fetching for Links, no sync, no update checks, no telemetry. The set of sites where someone holds 2FA Accounts is sensitive, and any request (even a favicon fetch) leaks it and adds an attack surface to an app that holds Secrets. Moving Accounts between Macs is done with an encrypted Backup file instead of sync.
