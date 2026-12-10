# The Secret can be revealed after owner authentication

The v1 spec said the Secret is never shown in clear text. The user asked to see and copy an Account's Secret and to show it as a QR code, so it can be added to another authenticator. The Manage window's edit form now does this, but only after macOS confirms the Mac's owner (`LAContext` with `.deviceOwnerAuthentication`: Touch ID, Apple Watch or the login password). The Keychain item itself has no access control that could do this prompt for us, especially in unsigned builds, so the check happens in the app before it shows anything.

## Consequences

The revealed Secret hides itself again after a minute, or when the form goes away. A copied Secret goes through the same clipboard clearing as a Code. The QR code is the Account's `otpauth://` URI, drawn locally with CoreImage, and the popover warns that anyone who scans it gets the Account's Codes. Anyone who can unlock the Mac can still reveal Secrets, which matches the app's trust boundary: no Touch ID gate on Codes (spec, Out of Scope).
