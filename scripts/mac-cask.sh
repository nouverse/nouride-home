#!/bin/sh
# Prints the `nouride-home` cask of nouverse/homebrew-tap for a release: the release workflow writes the whole file,
# so what the cask says is decided here, beside the build it installs.
#
#   scripts/mac-cask.sh 0.2.3 <the .dmg's sha256> adhoc|developer-id > Casks/nouride-home.rb
#
# The app is one universal build (Apple silicon and Intel), so the cask names no architecture. It updates itself from
# this repository's releases (tauri-plugin-updater), so the cask says `auto_updates true`: `brew upgrade` leaves it
# to the app instead of putting an older copy back over an update the app has already made (a cask named on the
# command line is still upgraded). An ad-hoc build is not notarized, and macOS refuses a quarantined copy of it: the
# cask clears the attribute after installing. A build signed with a Developer ID and notarized opens as it is, and
# keeps the attribute.
set -eu
version=$1
sha256=$2
mode=$3
echo "$version" | grep -Eq '^[0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3}$' || { echo "not a version: $version" >&2; exit 1; }
echo "$sha256" | grep -Eq '^[0-9a-f]{64}$' || { echo "not a sha256: $sha256" >&2; exit 1; }
case "$mode" in
  adhoc | developer-id) ;;
  *) echo "the third argument is adhoc or developer-id, not: $mode" >&2; exit 1 ;;
esac

cat <<CASK
cask "nouride-home" do
  version "$version"
  sha256 "$sha256"

  url "https://github.com/nouverse/nouride-home/releases/download/v#{version}/nouride-home-#{version}.dmg"
  name "Nouride Home"
  desc "Run Nouride on this computer and open its dashboard"
  homepage "https://github.com/nouverse/nouride-home"

  livecheck do
    url :url
    strategy :github_latest
  end

  auto_updates true
  depends_on macos: :ventura

  app "Nouride Home.app"
CASK

if [ "$mode" = adhoc ]; then
  cat <<'CASK'

  # The app is signed ad-hoc, not notarized: with the quarantine attribute Homebrew's download gives it, macOS refuses
  # to open it. Homebrew has no switch for this any more (`--no-quarantine` was removed in 6.0.14).
  postflight_steps do
    run "/usr/bin/xattr", args: ["-dr", "com.apple.quarantine", "{{appdir}}/Nouride Home.app"]
  end
CASK
fi

cat <<'CASK'

  zap launchctl: [
        "tech.nouverse.nouride.home.login",
        "tech.nouverse.nouride.home.nouride",
      ],
      trash:     [
        "~/Library/Application Support/tech.nouverse.nouride.home",
        "~/Library/Caches/tech.nouverse.nouride.home",
        "~/Library/HTTPStorages/tech.nouverse.nouride.home.binarycookies",
        "~/Library/LaunchAgents/tech.nouverse.nouride.home.login.plist",
        "~/Library/Preferences/tech.nouverse.nouride.home.plist",
        "~/Library/WebKit/tech.nouverse.nouride.home",
      ]
end
CASK
