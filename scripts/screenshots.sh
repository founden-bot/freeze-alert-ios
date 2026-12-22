#!/bin/bash
# App Store screenshots from the iPhone simulator (6.9" Pro Max, 1320 x 2868).
set -euo pipefail
mkdir -p build/screenshots
DEVICE=$(xcrun simctl list devices available -j | python3 -c '
import json,sys
d=json.load(sys.stdin)["devices"]
c=[x for rt,xs in d.items() if "iOS" in rt for x in xs if "Pro Max" in x["name"]]
c.sort(key=lambda x:x["name"])
print(c[-1]["udid"])')
echo "Simulator $DEVICE"
xcrun simctl boot "$DEVICE" || true
xcrun simctl bootstatus "$DEVICE" -b
xcrun simctl status_bar "$DEVICE" override --time "9:41" --batteryState charged --batteryLevel 100 --cellularBars 4 --wifiBars 3 || true
xcrun simctl install "$DEVICE" build/sim/Build/Products/Release-iphonesimulator/FreezeAlert.app
# shot <language> <name> <launch arguments>: the App Store pictures in English and in Spanish.
shot() {
  local lang=$1 out=$2; shift 2
  local locale=en_US; [ "$lang" = es ] && locale=es_US
  xcrun simctl launch --terminate-running-process "$DEVICE" now.waterdamagerepair.app -demo "$@" -AppleLanguages "($lang)" -AppleLocale "$locale"
  # A slow Mac shows the phone's home screen, then a white one, before the app has drawn. White is under 100 KB, the home screen's
  # wallpaper over 900 KB; a picture counts once two in a row lie between them and are nearly the same size.
  local png="build/screenshots/$lang-$out.png" size=0 last=0 tries=0
  while :; do
    sleep 3
    xcrun simctl io "$DEVICE" screenshot "$png" 2>/dev/null
    size=$(stat -f%z "$png")
    [ "$size" -gt 200000 ] && [ "$size" -lt 900000 ] && [ $((size - last)) -lt 9000 ] && [ $((last - size)) -lt 9000 ] && break
    last=$size; tries=$((tries + 1))
    [ "$tries" -lt 50 ] || { echo "$lang-$out never drew ($size bytes)"; exit 1; }
  done
}
shot en 00-warmup
rm build/screenshots/en-00-warmup.png
for lang in en es; do
  shot $lang 01-freeze
  shot $lang 02-burst -tab burst
  shot $lang 03-frozen -tab burst -frozen
  shot $lang 04-home -tab home
  shot $lang 05-costs -tab costs
done
sips -g pixelWidth -g pixelHeight build/screenshots/*.png
