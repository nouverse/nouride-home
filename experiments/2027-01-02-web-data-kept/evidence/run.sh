#!/bin/bash
# How long WebKit keeps what a page wrote in an app, on a Mac whose clock may be moved: a hosted CI runner, never a person's.
# Each day is one launch of the app, a day later on the clock than the last. Of four pages that were written and pressed on the
# first day, one is pressed every day, one is opened every day and never pressed again, and two are not opened again.
set -euo pipefail
cd "$(dirname "$0")"
ID=tech.nouverse.nouride.home.sevendays
DAYS=${DAYS:-33}
APP=${RUNNER_TEMP:-/tmp}/Proof.app
DATA=$HOME/Library/WebKit/$ID
mono() { python3 -c 'import time; print(int(time.monotonic()))'; }

mkdir -p "$APP/Contents/MacOS"
swiftc -O Proof.swift -o "$APP/Contents/MacOS/Proof"
cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>$ID</string><key>CFBundleExecutable</key><string>Proof</string>
<key>CFBundlePackageType</key><string>APPL</string><key>CFBundleName</key><string>Proof</string>
<key>NSAppTransportSecurity</key><dict><key>NSAllowsArbitraryLoads</key><true/></dict>
</dict></plist>
PLIST
codesign -s - -f "$APP"
sw_vers; defaults read /System/Library/Frameworks/WebKit.framework/Resources/Info.plist CFBundleVersion || true

echo "127.0.0.1 left.test opened.test used.test elsewhere.test" | sudo tee -a /etc/hosts > /dev/null
python3 serve.py & server=$!
sleep 1

records() { sqlite3 "file:$DATA/WebsiteData/ResourceLoadStatistics/observations.db?mode=ro" "$1" 2>&1; }
# The pages whose IndexedDB and localStorage are both on the disk.
kept() {
  local origin folder
  for origin in "$DATA"/WebsiteData/Default/*/*/origin; do
    [ -f "$origin" ] || continue
    folder=$(dirname "$origin")
    [ "$(find "$folder" -name 'IndexedDB.sqlite3' -o -name 'localstorage.sqlite3' | wc -l)" -ge 2 ] && strings -n 4 "$origin" | sed -n 2p
  done | sort | tr '\n' ' '
}
app() { "$APP/Contents/MacOS/Proof" "$@" 2> /dev/null; }
tomorrow() { sudo date "$(date -v+1d +%m%d%H%M%Y.%S)" > /dev/null; }
P=http://left.test:8899/ L=http://127.0.0.1:8899/ O=http://opened.test:8899/ U=http://used.test:8899/

real=$(date +%s) from=$(mono)
sudo systemsetup -setusingnetworktime off > /dev/null 2>&1 || true
back() {
  sudo date "$(date -r $((real + $(mono) - from)) +%m%d%H%M%Y.%S)" > /dev/null
  sudo systemsetup -setusingnetworktime on > /dev/null 2>&1 || true
  kill $server 2> /dev/null || true
}
trap back EXIT

echo "day 0, $(date +%F): each written and pressed"
app write "+$P" "+$L" "+$O" "+$U"
was=$(kept)
echo "  on the disk: $was"
for day in $(seq 1 "$DAYS"); do
  tomorrow
  said=$(app read "$O" "+$U")
  now=$(kept)
  echo "day $day, $(date +%F), day of use $(records 'select count(*) from OperatingDates') by WebKit's count, its records $(grep -o 'gone through.*\|not gone.*' <<< "$said"): on the disk: $now"
  [ "$now" = "$was" ] || echo "$said"
  was=$now
done
echo "last pressed, by WebKit's record: $(records "select group_concat(registrableDomain || ' ' || case when hadUserInteraction then date(mostRecentUserInteractionTime,'unixepoch') else 'never' end, ', ') from ObservedDomains")"
echo "the last day, $(date +%F): each read"
app read "$P" "$L" "$O" "$U"

# That a removal is seen here: the same app and pages, each written and pressed again, with WebKit told to keep nothing that
# was not pressed a moment ago (a switch of its own, for its developers), and the next day the page that is used is opened.
echo "control, $(date +%F): each written and pressed again"
app write "+$P" "+$L" "+$O" "+$U"
echo "  on the disk: $(kept)"
defaults write "$ID" InternalDebugIsFirstPartyWebsiteDataRemovalReproTestingEnabled -bool YES
tomorrow
echo "control, $(date +%F), with the switch on"
app read "$O" "+$U"
echo "  on the disk: $(kept)"
