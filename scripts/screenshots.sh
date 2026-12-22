#!/bin/bash
# App Store screenshots from the iPhone simulator (6.9" Pro Max, 1320 x 2868): the destination list, three trips and the install tab.
# -storePictures keeps prices off the plan cards: guideline 2.3.7 allows none in store pictures.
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
xcodebuild -project ESIMCompare.xcodeproj -scheme ESIMCompare -configuration Release -sdk iphonesimulator \
  -destination "id=$DEVICE" -derivedDataPath build/sim CODE_SIGNING_ALLOWED=NO build | tail -3
APP=build/sim/Build/Products/Release-iphonesimulator/ESIMCompare.app
xcrun simctl install "$DEVICE" "$APP"
# A picture taken before the app has drawn is a blank page of about 90 KB, where a real one is over 400 KB (build 22's
# install picture, 22 Dec 2026, on a slow runner): it is taken again until the app is on screen, and never published blank.
shot() {
  local file="build/screenshots/$1.png" size=0; shift
  xcrun simctl launch --terminate-running-process "$DEVICE" co.esimcompare.app -storePictures "$@"
  sleep 14
  for _ in 1 2 3 4 5 6 7 8; do
    xcrun simctl io "$DEVICE" screenshot "$file"
    size=$(wc -c < "$file")
    [ "$size" -gt 200000 ] && return 0
    echo "$file is blank ($size bytes), taking it again"
    sleep 8
  done
  echo "$file stayed blank"; return 1
}
shot 01-destinations
shot 02-japan -openDestination jp
shot 03-united-states -openDestination us
shot 04-thailand -openDestination th
shot 05-install -openInstall -sampleCode
sips -g pixelWidth -g pixelHeight build/screenshots/*.png
