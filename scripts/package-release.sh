#!/usr/bin/env bash
# Builds a universal (Apple silicon + Intel), ad-hoc signed MenuOTP.app in Release and packages it
# into dist/: MenuOTP-<version>.dmg (drag to Applications), MenuOTP-<version>.zip (what the in-app
# updater installs, ADR-0007) and SHA256SUMS.txt.
#
#   scripts/package-release.sh 1.2.0 [build-number]
#
# Ad-hoc signed and not notarized: the release notes tell users how to open it the first time.
set -euo pipefail

cd "$(dirname "$0")/.."

version="${1:?usage: scripts/package-release.sh <version> [build-number]}"
build_number="${2:-1}"
derived="build/DerivedData"

rm -rf "$derived/Build/Products/Release" dist
xcodebuild -project MenuOTP.xcodeproj -scheme MenuOTP -configuration Release \
    -derivedDataPath "$derived" -destination 'generic/platform=macOS' \
    ARCHS="arm64 x86_64" ONLY_ACTIVE_ARCH=NO \
    MARKETING_VERSION="$version" CURRENT_PROJECT_VERSION="$build_number" \
    CODE_SIGN_IDENTITY=- CODE_SIGN_STYLE=Manual DEVELOPMENT_TEAM= CODE_SIGN_ENTITLEMENTS= \
    build

app="$derived/Build/Products/Release/MenuOTP.app"
lipo -archs "$app/Contents/MacOS/MenuOTP"
codesign --verify --deep --strict "$app"
shown="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$app/Contents/Info.plist")"
[[ "$shown" == "$version" ]] || { echo "Info.plist says $shown, expected $version" >&2; exit 1; }

mkdir -p dist
ditto -c -k --sequesterRsrc --keepParent "$app" "dist/MenuOTP-$version.zip"
# A disk image with Applications beside the app, to drag it there.
staging="$(mktemp -d)"
cp -R "$app" "$staging/"
ln -s /Applications "$staging/Applications"
cp LICENSE NOTICE "$staging/"
# makehybrid + convert never mounts an image: `hdiutil create -srcfolder` does, and some Macs refuse
# with "no mountable file systems".
hdiutil makehybrid -hfs -hfs-volume-name "MenuOTP" -o "$staging.dmg" "$staging"
hdiutil convert "$staging.dmg" -format UDZO -o "dist/MenuOTP-$version.dmg"
rm -rf "$staging" "$staging.dmg"
(cd dist && shasum -a 256 MenuOTP-* > SHA256SUMS.txt)
ls -lh dist
