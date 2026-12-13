#!/bin/sh
# Prints latest.json, the update feed the Mac app reads at releases/latest/download/latest.json (the updater's
# endpoint in apps/desktop/src-tauri/tauri.conf.json): the release's version, and for both of the Mac's architectures
# the one universal app's tarball in this release with its signature.
#
#   scripts/mac-update-feed.sh 0.2.4 dist-mac/nouride-home-0.2.4.app.tar.gz.sig > dist-mac/latest.json
#
# The .sig is what `tauri signer sign --app-version <version>` writes beside the tarball: base64 on one line, which
# goes into the feed as it is. scripts/check-update-feed reads the feed back as the app does.
set -eu
version=$1
sig_file=$2
echo "$version" | grep -Eq '^[0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3}$' || { echo "not a version: $version" >&2; exit 1; }
sig=$(tr -d '\r\n' < "$sig_file")
echo "$sig" | grep -Eq '^[A-Za-z0-9+/]+={0,2}$' || { echo "$sig_file is not a signature" >&2; exit 1; }
# The app refuses a signature that is not bound to the version the feed announces (requireSignedVersion).
printf '%s' "$sig" | base64 -d 2>/dev/null | grep '^trusted comment: ' | tr '\t' '\n' | grep -Fxq "version:$version" || {
  echo "$sig_file is not a signature made for version $version (tauri signer sign --app-version $version)" >&2; exit 1
}
url="https://github.com/nouverse/nouride-home/releases/download/v$version/nouride-home-$version.app.tar.gz"

cat <<JSON
{
  "version": "$version",
  "pub_date": "$(date -u +%Y-%m-%dT%H:%M:%SZ)",
  "platforms": {
    "darwin-aarch64": { "signature": "$sig", "url": "$url" },
    "darwin-x86_64": { "signature": "$sig", "url": "$url" }
  }
}
JSON
