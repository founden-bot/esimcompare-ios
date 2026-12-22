#!/bin/bash
# The App Store preview file (iPhone 6.9"/6.7": 886 x 1920, 30 fps, 28 s, stereo AAC) from a take preview-record.sh made. The
# simulator writes a frame only when the screen changes, so the picture ends with the tour; its last frame is held 3 s and
# the silent track ends with it. Needs only ffmpeg, so it runs on a Linux runner.
set -euo pipefail
TAKE="${1:-}"   # the take's name: build/preview-raw$TAKE.mov in, build/preview$TAKE.mp4 and preview-sheet$TAKE.png out
ffmpeg -y -loglevel error -ss 0.5 -i build/preview-raw$TAKE.mov \
  -f lavfi -i anullsrc=channel_layout=stereo:sample_rate=44100 \
  -vf "scale=886:1920:force_original_aspect_ratio=increase,crop=886:1920,fps=30,tpad=stop_mode=clone:stop_duration=3" \
  -c:v libx264 -profile:v high -level 4.0 -pix_fmt yuv420p -b:v 10M -c:a aac -b:a 256k -shortest -t 28 -movflags +faststart \
  build/preview$TAKE.mp4
# End the silent track exactly with the picture (the encoder leaves it a fraction of a second longer).
VLEN=$(ffprobe -v error -select_streams v:0 -show_entries stream=duration -of csv=p=0 build/preview$TAKE.mp4)
ffmpeg -y -loglevel error -i build/preview$TAKE.mp4 -c copy -t "$VLEN" -movflags +faststart build/preview-cut$TAKE.mp4 && mv build/preview-cut$TAKE.mp4 build/preview$TAKE.mp4
# Check the frames (preview-sheet.png) for system banners before uploading: build 10 caught a simulator
# "Ready for Apple Intelligence" notification over its first seconds, which App Review refuses; record again if one shows.
ffprobe -v error -show_entries stream=codec_type,codec_name,profile,level,width,height,r_frame_rate,channels,duration -show_entries format=duration -of compact build/preview$TAKE.mp4
# Frames across the cut, to check it without playing it (a check only: it never blocks the release).
mkdir -p build/preview-frames$TAKE
DUR=$(ffprobe -v error -select_streams v:0 -show_entries stream=duration -of csv=p=0 build/preview$TAKE.mp4 || echo 20)
for t in $(python3 -c "d=float('$DUR'); print(' '.join(str(round(d*i/10+0.5,1)) for i in range(10)))"); do
  ffmpeg -y -loglevel error -ss "$t" -i build/preview$TAKE.mp4 -frames:v 1 -vf scale=442:958 "build/preview-frames$TAKE/f$(printf %05.1f "$t").png" || true
done
ffmpeg -y -loglevel error -pattern_type glob -i "build/preview-frames$TAKE/f*.png" -vf tile=10x1 -frames:v 1 build/preview-sheet$TAKE.png || true
ls build/preview-sheet$TAKE.png || true
