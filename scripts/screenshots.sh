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
  sleep 7
  xcrun simctl io "$DEVICE" screenshot "build/screenshots/$lang-$out.png"
}
shot en 00-warmup
sleep 8
rm build/screenshots/en-00-warmup.png
for lang in en es; do
  shot $lang 01-freeze
  shot $lang 02-burst -tab burst
  shot $lang 03-frozen -tab burst -frozen
  shot $lang 04-home -tab home
  shot $lang 05-costs -tab costs
done
sips -g pixelWidth -g pixelHeight build/screenshots/*.png
