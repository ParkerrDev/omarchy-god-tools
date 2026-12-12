#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
if [[ ! -f Runtime/build/hemu.wasm ]]; then ./build.sh; fi
./check.sh
mkdir -p dist
archive="omarchy-god-tools-$(jq -r .version manifest.json).tar.gz"
tar -czf "dist/$archive" --transform='s,^,omarchy-god-tools/,' \
  BarWidget.qml Reply.js manifest.json i18n Engine Runtime LICENSE README.md GodTools.png \
  io.github.parkerrdev.godtools.desktop build.sh install.sh check.sh package.sh tests
(cd dist && sha256sum "$archive" > "$archive.sha256")
echo "$PWD/dist/$archive"
