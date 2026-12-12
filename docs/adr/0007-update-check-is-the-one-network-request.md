# The update check is the one network request

MenuOTP makes no network requests (ADR-0002) with one exception, asked for by the owner: the in-app updater. It asks GitHub for the latest release of `loco1842/menuotp` (`api.github.com/repos/loco1842/menuotp/releases/latest`) a few seconds after launch and then once a day while **Check for updates automatically** is on (the default), or when the user chooses **Check for Updates…**; and, only when the user chooses to install, it downloads that release's zip and `SHA256SUMS.txt`. Nothing about the Vault, its Accounts or their sites is sent: GitHub sees an IP address and a `User-Agent: MenuOTP`. Turning the setting off leaves only the checks the user asks for.

The updater is our own, modelled on textier's, not Sparkle: Sparkle would be a second third-party dependency (ADR-0003's reason for avoiding one), an appcast to publish and an EdDSA key to keep. Releases are ad-hoc signed and published by GitHub Actions from a version tag, so the GitHub account and HTTPS are the trust; before changing anything the updater checks the zip against the release's SHA-256 checksum and that the app inside is MenuOTP (`dev.loco.menuotp`) at the version offered, then swaps it in for the running app and relaunches. Anything wrong leaves the installed app as it was.

## Consequences

Ad-hoc signing changes the app's code signature on every release, so after an update macOS may ask once to let MenuOTP read its Keychain items again (the Vault falls back to the login keychain in an ad-hoc build, ADR-0001), and Screen Recording may need granting again for Scan from screen. Signing with a Developer ID and notarizing would remove these prompts and the first-launch Gatekeeper warning; moving to it changes the workflow, not the updater.
