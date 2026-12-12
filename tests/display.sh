#!/usr/bin/env bash
# Exercise Qt's real image loader and the Wayland compositor on a separate desk.
set -euo pipefail
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
desk=$(agent-ws new "godframes$$")
cleanup() {
  agent-ws close "$desk"
  rm -r "$tmp"
}
trap cleanup EXIT
agent-ws run --desk "$desk" env GOD_TOOL=desktop qs -p "$PWD/Engine/Window.qml"
shot() {
  agent-ws shot "$desk" "$tmp/frame.png" >/dev/null
  # The white TempleOS desktop fills most of the output, even with letterboxing.
  magick "$tmp/frame.png" -resize 1x1! -format '%[fx:mean > 0.4]' info:
}
for ((i=0;i<80;i++)); do
  if [[ $(shot) == 1 ]]; then break; fi
  sleep .1
done
(( i < 80 )) || { echo "No TempleOS desktop" >&2; exit 1; }
# Compare the left command window below the title strip, outside the clock.
prompt() {
  magick "$tmp/frame.png" -gravity center -crop 36%x65%-300+0 +repage -format '%#' info:
}
before=$(prompt)
agent-ws key "$desk" n
for ((i=0;i<60;i++)); do
  [[ $(shot) == 1 ]] || { echo "Black frame after startup at sample $i" >&2; exit 1; }
done
[[ $(prompt) != "$before" ]] || { echo "Guest display did not update" >&2; exit 1; }
echo "The guest responded and all 60 desktop samples stayed visible."
