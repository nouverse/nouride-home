#!/bin/sh
# Prints the lines a release's notes end with: where each app is downloaded and how it is installed. The release
# workflow adds them once, below the notes written for the release.
#
#   scripts/release-downloads.sh 0.2.3 adhoc|developer-id
#
# The links are this release's own files under the names that never change; the page for the newest release is
# https://github.com/nouverse/nouride-home/releases/latest/download/<name>. What is said of the Mac's first opening
# follows how the build was signed (scripts/mac-signing-mode): only an ad-hoc build is stopped by macOS.
set -eu
version=$1
mode=$2
echo "$version" | grep -Eq '^[0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3}$' || { echo "not a version: $version" >&2; exit 1; }
base="https://github.com/nouverse/nouride-home/releases/download/v$version"

cat <<NOTES

## Downloads

- **Android** (a phone, a tablet or a TV): [nouride-home.apk]($base/nouride-home.apk). Open it on the device and allow installing when Android asks.
- **Mac** (Apple silicon or Intel, macOS 13 or later): [nouride-home-macos.dmg]($base/nouride-home-macos.dmg). Open it and drag Nouride Home to Applications.
NOTES

case "$mode" in
  adhoc)
    cat <<'NOTES'
  - The first time, macOS says "Nouride Home" Not Opened: the app is not notarized by Apple yet. Press Done, open **System Settings**, **Privacy & Security**, scroll down to "Nouride Home" was blocked to protect your Mac, and press **Open Anyway** (macOS asks you to confirm). After that it opens like any app.
  - With [Homebrew](https://brew.sh) there is nothing to allow: `brew install --cask nouverse/tap/nouride-home`.
NOTES
    ;;
  developer-id)
    cat <<'NOTES'
  - Or with [Homebrew](https://brew.sh): `brew install --cask nouverse/tap/nouride-home`.
NOTES
    ;;
  *)
    echo "the second argument is adhoc or developer-id, not: $mode" >&2
    exit 1
    ;;
esac

cat <<NOTES
- The same files carry the version in their names too (\`nouride-home-$version.apk\`, \`nouride-home-$version.dmg\`), and each has its \`.sha256\` beside it.
NOTES
