#!/bin/bash
# Whether Android keeps what Nouride's dashboard wrote in the app's web view. On an emulator of a hosted CI runner, never a
# person's phone: the released app, aimed at a Nouride on the runner as at another computer. It is ended in each of the ways
# Android ends an app, opened again with Nouride's answers held back, and what it shows then is what it kept. Then it is
# ended ten seconds after a sign-in: the released app, and the one built from this repository (BUILT, its debug build).
set -euo pipefail
cd "$(dirname "$0")"; HERE=$PWD
OUT=${OUT:-/tmp/out}; mkdir -p "$OUT"
APP=tech.nouverse.nouride.home
OLD=35 NEW=36
export ANDROID_AVD_HOME=$HOME/avd PATH="$HOME/.bun/bin:$ANDROID_HOME/platform-tools:$PATH"; mkdir -p "$ANDROID_AVD_HOME"
TOOLS=$ANDROID_HOME/cmdline-tools/latest/bin
say() { echo "== $* ($(date -u +%T))"; }

say "the machine"
echo 'KERNEL=="kvm", GROUP="kvm", MODE="0666", OPTIONS+="static_node=kvm"' | sudo tee /etc/udev/rules.d/99-kvm4all.rules > /dev/null
sudo udevadm control --reload-rules; sudo udevadm trigger --name-match=kvm
df -h / | tail -1

nouride() {
  curl -fsSL https://bun.com/install | bash -s "bun-v1.5.0" > /dev/null 2>&1
  git clone -q --depth 1 --branch feat/v0.8.75-opens-from-device https://github.com/nouverse/nouride "$HOME/nouride"
  cd "$HOME/nouride"; git log --oneline -1
  bun install --frozen-lockfile > /dev/null 2>&1; bun run build:dashboard > "$OUT/build.log" 2>&1
  N=$HOME/install/.nouride; mkdir -p "$N/data" "$N/workspace" "$N/agents/nova"
  printf '# IDENTITY\n- Name: Nova\nHelps at home.\n' > "$N/agents/nova/IDENTITY.md"
  printf '[agent]\ndisplay_name = "Nova"\n' > "$N/agents/nova/config.toml"
  printf '[daemon]\ndata_dir = "%s/data"\nagents_dir = "%s/agents"\nworkspace_dir = "%s/workspace"\norchestrator = "nova"\n\n[dashboard]\nenabled = true\nhost = "127.0.0.1"\nport = 18490\n\n[control]\nchat = true\n\n[providers.standin]\nkind = "openai"\nbase_url = "http://127.0.0.1:18493/v1"\napi_key = "stand_in_key"\n\n[llm.defaults]\nprovider = "standin"\nmodel = "mock-model"\n' "$N" "$N" "$N" > "$N/config.toml"
  head -c 24 /dev/urandom | base64 | tr -d '/+=\n' > "$HOME/word"
  setsid python3 "$HERE/model.py" 18493 > "$OUT/model.log" 2>&1 < /dev/null &
  NOURIDE_CONFIG=$N/config.toml STAND_IN_KEY=none INITIAL_ADMIN_USERNAME=e2e INITIAL_ADMIN_PASSWORD=$(cat "$HOME/word") \
    setsid bun apps/engine/src/cli/main.ts start > "$OUT/nouride.log" 2>&1 < /dev/null &
  setsid bun "$HERE/between.ts" 18491 18490 "$HOME/held" > "$OUT/between.log" 2>&1 < /dev/null &
  for _ in $(seq 90); do curl -sf 127.0.0.1:18491/health > /dev/null && break; sleep 1; done
  curl -s 127.0.0.1:18491/health | head -c 160; echo
  python3 "$HERE/seed.py" http://127.0.0.1:18490 "$(cat "$HOME/word")" > "$HOME/session"
}
images() {
  yes | "$TOOLS/sdkmanager" --licenses > /dev/null 2>&1 || true
  "$TOOLS/sdkmanager" --install emulator platform-tools "system-images;android-$OLD;google_apis;x86_64" "system-images;android-$NEW;google_apis;x86_64" > "$OUT/images.log" 2>&1
  for api in $OLD $NEW; do echo no | "$TOOLS/avdmanager" create avd -n "api$api" -k "system-images;android-$api;google_apis;x86_64" --device pixel_6 > /dev/null 2>&1; done
  gh release download v0.2.4 -R nouverse/nouride-home -p nouride-home.apk -O "$HOME/app-0.2.4.apk"
  gh release download v0.2.5 -R nouverse/nouride-home -p nouride-home.apk -O "$HOME/app-0.2.5.apk"
}
say "Nouride, its conversation, the emulator's images and the app"
(nouride) > "$OUT/setup-nouride.log" 2>&1 & first=$!
(images) > "$OUT/setup-images.log" 2>&1 & second=$!
wait $first || { cat "$OUT/setup-nouride.log"; tail -30 "$OUT/nouride.log"; exit 1; }
wait $second || { cat "$OUT/setup-images.log"; tail -20 "$OUT/images.log"; exit 1; }
cat "$OUT/setup-nouride.log"; df -h / | tail -1

start() { # <api>
  setsid "$ANDROID_HOME/emulator/emulator" -avd "api$1" -no-window -no-audio -no-boot-anim -gpu swiftshader_indirect -no-snapshot -memory 4096 -cores 3 > "$OUT/emulator-$1.log" 2>&1 < /dev/null &
  up
}
up() {
  timeout 120 adb wait-for-device
  timeout 300 adb shell 'while [ "$(getprop sys.boot_completed)" != 1 ]; do sleep 1; done'
  for _ in $(seq 10); do adb root > /dev/null 2>&1 && break; sleep 3; done
  sleep 3; timeout 60 adb wait-for-device
  adb shell setprop debug.wm.disable_deprecated_target_sdk_dialog 1
  adb shell settings put global hide_error_dialogs 1
}
webview() { adb shell dumpsys webviewupdate | grep -i "current webview package" | tr -d '\r' | sed 's/^ *//'; }

say "the next web view, from the image of Android's next version"
start $NEW
webview
adb shell "pm list packages -f --show-versioncode --match-libraries" 2> /dev/null | tr -d '\r' | grep -iE "webview|trichrome" | tee "$OUT/newer.txt" || true
mkdir -p "$HOME/newer"
sed -nE 's/^package:(.*\.apk)=.*/\1/p' "$OUT/newer.txt" | while read -r path; do adb pull "$path" "$HOME/newer/$(echo "$path" | tr '/' '_')" < /dev/null > /dev/null && echo "took $path"; done
adb emu kill > /dev/null; sleep 8; adb kill-server; sleep 2

say "the phone: Android $OLD"
start $OLD
webview
adb shell getprop ro.product.cpu.abilist
adb install "$HOME/app-0.2.4.apk"
version() { adb shell dumpsys package $APP | grep -m1 versionName | tr -d ' \r'; }
version

aim() {
  printf '<?xml version="1.0" encoding="utf-8" standalone="yes" ?>\n<map>\n    <string name="where">REMOTE</string>\n    <string name="address">http://10.0.2.2:18491</string>\n</map>\n' > "$HOME/place.xml"
  adb push "$HOME/place.xml" /data/local/tmp/place.xml > /dev/null
  adb shell "d=/data/data/$APP/shared_prefs; mkdir -p \$d; cp /data/local/tmp/place.xml \$d/place.xml; chown -R \$(stat -c %u:%g /data/data/$APP) \$d; chmod 771 \$d; chmod 660 \$d/place.xml; restorecon -R \$d"
}
pid() { adb shell pidof $APP | tr -d '\r' || true; }
open() {
  adb shell am start -W -n $APP/tech.nouverse.nouride.android.ui.DashboardActivity | grep -iE "status|error" || true
  for _ in $(seq 30); do [ -n "$(pid)" ] && break; sleep 1; done
  adb forward tcp:9333 "localabstract:webview_devtools_remote_$(pid)" > /dev/null
}
again() { # <what happened>
  [ -z "$(pid)" ] && gone=yes || gone=no
  echo 10 > "$HOME/held"
  open
  echo "$1 | its process was gone before: $gone | $(version) | $(webview | sed 's/.*(//; s/)//') | $(bun "$HERE/page.ts" again "$(cat "$HOME/session")" "$OUT/$2.png")" | tee -a "$OUT/table.txt"
  rm -f "$HOME/held"; sleep 8
}
signed_in() { aim; open; bun page.ts sign-in "$(cat "$HOME/word")" "$(cat "$HOME/session")"; }
put_away_and_killed() { adb shell input keyevent KEYCODE_HOME; sleep 2; adb shell kill -9 "$(pid)"; sleep 1; }
say "signed in, and the conversation read once"
signed_in
adb exec-out screencap -p > "$OUT/0-signed-in.png"
# A web view writes its cookies down every half minute.
sleep 40

say "ended and opened again"
put_away_and_killed
again "killed in the background" 1-killed
adb shell am force-stop $APP; sleep 1
again "stopped by its person" 2-stopped
adb install -r "$HOME/app-0.2.5.apk"
again "the app updated" 3-app-updated
adb shell input keyevent KEYCODE_HOME; sleep 2; adb reboot; sleep 25; up; sleep 20; adb shell uptime
again "the phone started again" 4-started-again
say "the web view updated"
for apk in "$HOME"/newer/*TrichromeLibrary.apk "$HOME"/newer/*WebViewGoogle.apk; do echo "$apk"; adb install -r "$apk" || true; done
webview
again "the web view updated" 5-web-view-updated
say "the control: its data cleared"
adb shell pm clear $APP; aim; open; echo "its data cleared | $(bun page.ts kept)" | tee -a "$OUT/table.txt"

say "ended ten seconds after a sign-in"
signed_in; sleep 3; put_away_and_killed
again "ended ten seconds after a sign-in" 6-released
if [ -n "${BUILT:-}" ]; then
  adb install "$BUILT"; APP=$APP.dev; sleep 15
  signed_in; sleep 3; put_away_and_killed
  again "the same, this repository's app" 7-built
fi
say "done"; cat "$OUT/table.txt"
