#!/bin/bash
# App Store app preview (iPhone 6.9"/6.7": 886 x 1920, 30 fps, 25 s, stereo AAC), recorded from the real app
# playing its -demoTour on the simulator that screenshots.sh booted and installed.
set -euo pipefail
DEVICE=$(xcrun simctl list devices booted -j | python3 -c '
import json,sys
d=json.load(sys.stdin)["devices"]
print([x for xs in d.values() for x in xs if "Pro Max" in x["name"]][0]["udid"])')
xcrun simctl terminate "$DEVICE" co.esimcompare.app || true
rm -f build/preview-raw.mov build/preview.mp4
xcrun simctl io "$DEVICE" recordVideo --codec=h264 --force build/preview-raw.mov &
REC=$!
sleep 2
xcrun simctl launch "$DEVICE" co.esimcompare.app -demoTour
sleep 28
kill -INT "$REC" || true
pkill -INT -f "simctl io $DEVICE recordVideo" || true
wait "$REC" || true
sleep 2
ls -la build/preview-raw.mov
ffmpeg -y -loglevel error -ss 1.5 -t 25 -i build/preview-raw.mov \
  -f lavfi -i anullsrc=channel_layout=stereo:sample_rate=44100 \
  -vf "scale=886:1920:force_original_aspect_ratio=increase,crop=886:1920,fps=30" \
  -c:v libx264 -profile:v high -pix_fmt yuv420p -b:v 10M -c:a aac -b:a 256k -shortest -movflags +faststart \
  build/preview.mp4
ffprobe -v error -show_entries stream=codec_type,codec_name,width,height,r_frame_rate,channels -show_entries format=duration -of compact build/preview.mp4
# A poster frame for checking the cut without playing it.
ffmpeg -y -loglevel error -ss 12 -i build/preview.mp4 -frames:v 1 build/preview-frame-12s.png
