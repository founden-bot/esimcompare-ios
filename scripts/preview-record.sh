#!/bin/bash
# Records the App Store app preview from the real app playing its -demoTour on the simulator that screenshots.sh booted and
# installed. The app is launched first and recording starts once its destination list is up, so the preview opens on the
# app, not on a launch screen. preview-encode.sh makes the App Store file from the recording, on any machine with ffmpeg.
set -euo pipefail
TAKE="${1:-}"   # optional take name: preview-raw$TAKE.mov
DEVICE=$(xcrun simctl list devices booted -j | python3 -c '
import json,sys
d=json.load(sys.stdin)["devices"]
print([x for xs in d.values() for x in xs if "Pro Max" in x["name"]][0]["udid"])')
xcrun simctl terminate "$DEVICE" co.esimcompare.app || true
rm -f build/preview-raw$TAKE.mov
xcrun simctl launch "$DEVICE" co.esimcompare.app -demoTour
sleep 3
xcrun simctl io "$DEVICE" recordVideo --codec=h264 --force build/preview-raw$TAKE.mov &
REC=$!
sleep 31
kill -INT "$REC" || true
wait "$REC" || true
sleep 2
ls -la build/preview-raw$TAKE.mov
