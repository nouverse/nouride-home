#!/bin/sh
# Turns the release build of the Mac app into what a release attaches: nouride-home-<version>.dmg and its .sha256,
# and the same file again as nouride-home-macos.dmg, the name that never changes, so a page links
# releases/latest/download/nouride-home-macos.dmg once and for good; and nouride-home-<version>.app.tar.gz, the same
# app for the app's own update, which the release workflow signs with the updater key (scripts/mac-update-feed.sh).
#
#   scripts/package-mac.sh "target/universal-apple-darwin/release/bundle/macos/Nouride Home.app" 0.2.3 <out dir>
#
# Refuses an app whose bundle id or version is not the release's, or that is not one build for both Apple silicon and
# Intel. Then signs it, checks the signature, and puts the app in a compressed disk image next to a link to
# /Applications, so it can be dragged there. macOS only (codesign, hdiutil, lipo, PlistBuddy, notarytool).
#
# Two ways to sign, by MAC_SIGN_IDENTITY:
# - unset or `-`: ad-hoc (`codesign -s -`). No Apple Developer ID, so the app is not notarized, and macOS stops a
#   downloaded copy at its first opening.
# - a signing identity (its SHA-1, as scripts/mac-identity.sh prints it): a "Developer ID Application" certificate,
#   with the hardened runtime and a timestamp, then notarized by Apple and stapled, the app and the disk image both,
#   so a copy opens with no network too. Needs MAC_NOTARY_KEY (the path of an App Store Connect API key, .p8),
#   MAC_NOTARY_KEY_ID and MAC_NOTARY_ISSUER; MAC_SIGN_KEYCHAIN names the keychain the identity is in.
set -eu
app=$1
version=$2
out=$3
ID=tech.nouverse.nouride.home
FIXED=nouride-home-macos.dmg
plist="$app/Contents/Info.plist"
identity=${MAC_SIGN_IDENTITY:--}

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

# One app for every Mac: each executable in it carries both architectures.
binary="$app/Contents/MacOS/$(field CFBundleExecutable)"
archs=$(lipo -archs "$binary")
for arch in arm64 x86_64; do
  case " $archs " in
    *" $arch "*) ;;
    *) echo "the app is built for [$archs], not for $arch too: build it with --target universal-apple-darwin" >&2; exit 1 ;;
  esac
done

stage=$(mktemp -d)
trap 'rm -rf "$stage"' EXIT

# Sends $1 to Apple's notary service and waits for its answer. Anything but Accepted fails, with Apple's log.
notarize() {
  xcrun notarytool submit "$1" --key "$MAC_NOTARY_KEY" --key-id "$MAC_NOTARY_KEY_ID" --issuer "$MAC_NOTARY_ISSUER" \
    --wait --output-format json > "$stage/notary.json" || { cat "$stage/notary.json" >&2; exit 1; }
  status=$(/usr/bin/plutil -extract status raw -o - "$stage/notary.json")
  [ "$status" = Accepted ] || {
    echo "Apple's notary service answered $status for $1" >&2
    id=$(/usr/bin/plutil -extract id raw -o - "$stage/notary.json")
    xcrun notarytool log "$id" --key "$MAC_NOTARY_KEY" --key-id "$MAC_NOTARY_KEY_ID" --issuer "$MAC_NOTARY_ISSUER" >&2 || true
    exit 1
  }
}

if [ "$identity" = - ]; then
  codesign --force --deep --sign - "$app"
  codesign --verify --deep --strict "$app"
  codesign -dv "$app" 2>&1 | grep -q '^Signature=adhoc$' || { echo "the app is not signed ad-hoc" >&2; exit 1; }
else
  : "${MAC_NOTARY_KEY:?a Developer ID build is notarized: MAC_NOTARY_KEY is the notary API key (.p8)}"
  : "${MAC_NOTARY_KEY_ID:?MAC_NOTARY_KEY_ID is that key's id}"
  : "${MAC_NOTARY_ISSUER:?MAC_NOTARY_ISSUER is the key's issuer id}"
  codesign --force --deep --options runtime --timestamp --sign "$identity" ${MAC_SIGN_KEYCHAIN:+--keychain "$MAC_SIGN_KEYCHAIN"} "$app"
  codesign --verify --deep --strict "$app"
  signed=$(codesign -dvv "$app" 2>&1)
  echo "$signed" | grep -q '^Authority=Developer ID Application: ' || { echo "the app is not signed with a Developer ID Application certificate" >&2; exit 1; }
  echo "$signed" | grep -Eq '^CodeDirectory .*flags=0x[0-9a-f]+\(.*runtime.*\)' || { echo "the app is not signed with the hardened runtime" >&2; exit 1; }
  echo "$signed" | grep -q '^Timestamp=' || { echo "the app's signature has no timestamp" >&2; exit 1; }
  # The app first, so the copy a person drags to Applications carries its own ticket.
  ditto -c -k --keepParent "$app" "$stage/app.zip"
  notarize "$stage/app.zip"
  xcrun stapler staple "$app"
fi

mkdir "$stage/image"
ditto "$app" "$stage/image/Nouride Home.app"
ln -s /Applications "$stage/image/Applications"
mkdir -p "$out"
dmg="$out/nouride-home-$version.dmg"
rm -f "$dmg"
hdiutil create -quiet -volname "Nouride Home" -srcfolder "$stage/image" -fs HFS+ -format UDZO "$dmg"
hdiutil verify -quiet "$dmg"

# The app's own update (tauri-plugin-updater) unpacks a tarball whose one top folder is the app, and puts that folder
# in place of the installed app. Made here from the app as it is in the disk image, signed (and stapled), not by
# Tauri's bundler, whose own tarball is made before the app is signed. COPYFILE_DISABLE keeps macOS's tar from adding
# ._ files for extended attributes: the signature is inside the bundle.
tarball="$out/nouride-home-$version.app.tar.gz"
COPYFILE_DISABLE=1 tar -C "$stage/image" -czf "$tarball" "Nouride Home.app"
[ "$(tar -tzf "$tarball" | cut -d/ -f1 | sort -u)" = "Nouride Home.app" ] || { echo "the tarball holds more than the app" >&2; exit 1; }

if [ "$identity" != - ]; then
  codesign --force --timestamp --sign "$identity" ${MAC_SIGN_KEYCHAIN:+--keychain "$MAC_SIGN_KEYCHAIN"} "$dmg"
  notarize "$dmg"
  xcrun stapler staple "$dmg"
  xcrun stapler validate "$dmg"
  # What Gatekeeper will say to a person who downloaded it.
  spctl --assess --type open --context context:primary-signature --verbose=2 "$dmg"
  spctl --assess --type execute --verbose=2 "$app"
fi

# The same line `sha256sum` writes, as the APK's .sha256 has: `shasum -a 256 -c` and `sha256sum -c` both read it.
cp "$dmg" "$out/$FIXED"
(cd "$out" && shasum -a 256 "nouride-home-$version.dmg" > "nouride-home-$version.dmg.sha256" && shasum -a 256 "$FIXED" > "$FIXED.sha256")
ls -l "$dmg" "$out/$FIXED" "$tarball"
cat "$dmg.sha256" "$out/$FIXED.sha256"
