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
shot() { xcrun simctl launch --terminate-running-process "$DEVICE" co.esimcompare.app -storePictures "$@"; sleep 14; }
shot; xcrun simctl io "$DEVICE" screenshot build/screenshots/01-destinations.png
shot -openDestination jp; xcrun simctl io "$DEVICE" screenshot build/screenshots/02-japan.png
shot -openDestination us; xcrun simctl io "$DEVICE" screenshot build/screenshots/03-united-states.png
shot -openDestination th; xcrun simctl io "$DEVICE" screenshot build/screenshots/04-thailand.png
shot -openInstall -sampleCode; xcrun simctl io "$DEVICE" screenshot build/screenshots/05-install.png
sips -g pixelWidth -g pixelHeight build/screenshots/*.png
