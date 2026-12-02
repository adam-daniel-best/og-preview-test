#!/bin/bash
# Bumps the ?v= number on every OG image address, checks the images,
# then commits and pushes (after asking you first).
#
# Usage: ./bump-version.sh

set -euo pipefail

cd "$(dirname "$0")"

SLUG_DIR=$(ls -d og-test-*/ 2>/dev/null | head -n 1)
SLUG_DIR=${SLUG_DIR%/}
if [ -z "$SLUG_DIR" ]; then
  echo "Couldn't find the og-test-* folder." >&2
  exit 1
fi

MAX_BYTES=$((300 * 1024))
problems=0

echo "Checking images in $SLUG_DIR/images"
for img in "$SLUG_DIR"/images/default.png "$SLUG_DIR"/images/broadband.png \
           "$SLUG_DIR"/images/sim-only.png "$SLUG_DIR"/images/devices.png; do
  if [ ! -f "$img" ]; then
    echo "  MISSING  $img"
    problems=1
    continue
  fi
  width=$(sips -g pixelWidth "$img" | awk '/pixelWidth/ {print $2}')
  height=$(sips -g pixelHeight "$img" | awk '/pixelHeight/ {print $2}')
  bytes=$(stat -f%z "$img")
  kb=$((bytes / 1024))
  name=$(basename "$img")

  if [ "$width" != "1200" ] || [ "$height" != "630" ]; then
    echo "  WRONG SIZE  $name is ${width} x ${height}, needs to be 1200 x 630"
    problems=1
  else
    echo "  OK  $name is 1200 x 630 (${kb} KB)"
  fi

  if [ "$bytes" -gt "$MAX_BYTES" ]; then
    echo "  WARNING  $name is ${kb} KB, over 300 KB. Some apps may not show it."
  fi
done

if [ "$problems" -ne 0 ]; then
  read -r -p "Some images have problems. Carry on anyway? (y/N) " answer
  case "$answer" in
    [yY]*) ;;
    *) echo "Stopped. Nothing changed."; exit 1 ;;
  esac
fi

# Bump ?v= on every image address in the pages (og:image, twitter:image
# and the image shown on the page itself).
for page in "$SLUG_DIR"/default.html "$SLUG_DIR"/broadband.html \
            "$SLUG_DIR"/sim-only.html "$SLUG_DIR"/devices.html; do
  perl -pi -e 's/(\.png\?v=)(\d+)/$1.($2+1)/ge' "$page"
done

new_version=$(grep -o 'og:image" content="[^"]*?v=[0-9]*' "$SLUG_DIR/default.html" | grep -o '[0-9]*$')
echo
echo "Image version is now v=$new_version"
echo
git add -A
git status --short
echo

read -r -p "Commit and push these changes? (y/N) " answer
case "$answer" in
  [yY]*)
    git commit -q -m "Bump OG image version to v=$new_version"
    git push -q
    echo "Pushed. GitHub Pages usually updates within a minute or two."
    ;;
  *)
    echo "Not committed. The version bump is still in your files, so run git commit and git push yourself when ready."
    ;;
esac
