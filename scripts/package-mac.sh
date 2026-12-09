#!/bin/sh
# Turns the release build of the Mac app into what a release attaches: nouride-home-<version>.dmg and its .sha256.
#
#   scripts/package-mac.sh "target/release/bundle/macos/Nouride Home.app" 0.2.3 <out dir>
#
# Refuses an app whose bundle id or version is not the release's, signs it ad-hoc (`codesign -s -`: there is no
# Apple Developer ID yet, so the app is not notarized either), checks the signature, and puts the app in a compressed
# disk image next to a link to /Applications, so it can be dragged there. macOS only (codesign, hdiutil, PlistBuddy).
set -eu
app=$1
version=$2
out=$3
ID=tech.nouverse.nouride.home
plist="$app/Contents/Info.plist"

field() { /usr/libexec/PlistBuddy -c "Print :$1" "$plist"; }
[ "$(field CFBundleIdentifier)" = "$ID" ] || { echo "the app's bundle id is $(field CFBundleIdentifier), not $ID" >&2; exit 1; }
[ "$(field CFBundleShortVersionString)" = "$version" ] || {
  echo "the app says version $(field CFBundleShortVersionString), the release is $version" >&2; exit 1
}

# apps/desktop/src-tauri/Info.plist, which Tauri merges in: without it a Nouride at a tailnet address does not open.
[ "$(field NSAppTransportSecurity:NSExceptionDomains:100.64.0.0/10:NSExceptionAllowsInsecureHTTPLoads 2>/dev/null)" = true ] || {
  echo "the app's Info.plist does not open plain HTTP for 100.64.0.0/10" >&2; exit 1
}
if /usr/libexec/PlistBuddy -c "Print :NSAppTransportSecurity:NSAllowsArbitraryLoads" "$plist" >/dev/null 2>&1; then
  echo "the app's Info.plist allows every plain HTTP load" >&2; exit 1
fi

codesign --force --deep --sign - "$app"
codesign --verify --deep --strict "$app"
codesign -dv "$app" 2>&1 | grep -q '^Signature=adhoc$' || { echo "the app is not signed ad-hoc" >&2; exit 1; }

stage=$(mktemp -d)
trap 'rm -rf "$stage"' EXIT
ditto "$app" "$stage/Nouride Home.app"
ln -s /Applications "$stage/Applications"
mkdir -p "$out"
dmg="$out/nouride-home-$version.dmg"
rm -f "$dmg"
hdiutil create -quiet -volname "Nouride Home" -srcfolder "$stage" -fs HFS+ -format UDZO "$dmg"
hdiutil verify -quiet "$dmg"
# The same line `sha256sum` writes, as the APK's .sha256 has: `shasum -a 256 -c` and `sha256sum -c` both read it.
(cd "$out" && shasum -a 256 "nouride-home-$version.dmg" > "nouride-home-$version.dmg.sha256")
ls -l "$dmg"
cat "$dmg.sha256"
