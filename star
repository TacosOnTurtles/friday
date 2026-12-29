#!/bin/sh
# Shows the star bar at the bottom of the screen, with a made-up story. Friday isn't running.
#   ./star             plays the whole story once, about half a minute
#   ./star asking      stays on one face for a minute; Control-C ends it
#   ./star check       runs it unseen, and says how smooth it was
#   ./star video       saves the story as .build/star-dark.mp4, without showing it
set -eu
cd "$(dirname "$0")"
swift build -q --scratch-path .build/practice --product star-demo
demo=.build/practice/debug/star-demo
[ "${1:-}" = video ] || exec "$demo" "$@"
kind=${2:-dark}
parts=$(mktemp -d)
trap 'rm -rf "$parts"' EXIT
for i in 0 1 2 3; do
  "$demo" frames $i 4 "$kind" | ffmpeg -v error -y -f rawvideo -pix_fmt rgba -s 1920x1080 -r 60 -i - \
    -c:v libx264 -preset fast -crf 16 -pix_fmt yuv420p "$parts/$i.mp4" &
  echo "file '$parts/$i.mp4'" >> "$parts/list"
done
wait
ffmpeg -v error -y -f concat -safe 0 -i "$parts/list" -c copy -movflags +faststart ".build/star-$kind.mp4"
echo ".build/star-$kind.mp4"
