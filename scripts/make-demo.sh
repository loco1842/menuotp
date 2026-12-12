#!/usr/bin/env bash
# Records the README demo: a Debug MenuOTP in demo mode (MENUOTP_DEMO_FRAMES, see DemoMode.swift)
# runs on an in-memory Vault of made-up Accounts, never the Keychain, and screenshots its popover and
# Manage window (it takes the screen for about 20 s; keep your hands off). Then
# scripts/make-demo.swift assembles docs/demo/demo.mp4 and docs/demo/demo.gif.
# Needs Screen Recording for the terminal. MenuOTP's preferences are saved and put back.
set -euo pipefail

cd "$(dirname "$0")/.."

xcodebuild -project MenuOTP.xcodeproj -scheme MenuOTP -derivedDataPath DerivedData \
    CODE_SIGN_IDENTITY=- CODE_SIGN_STYLE=Manual DEVELOPMENT_TEAM= CODE_SIGN_ENTITLEMENTS= build -quiet

work="$(mktemp -d)"
defaults export dev.loco.menuotp "$work/preferences.plist" 2>/dev/null || true
restore() {
    [[ -f "$work/preferences.plist" ]] && defaults import dev.loco.menuotp "$work/preferences.plist"
    rm -rf "$work"
}
trap restore EXIT

MENUOTP_DEMO_FRAMES="$work/frames" caffeinate -d -i DerivedData/Build/Products/Debug/MenuOTP.app/Contents/MacOS/MenuOTP
swift scripts/make-demo.swift "$work/frames" docs/demo
ls -lh docs/demo
