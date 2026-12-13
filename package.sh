#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
if [[ ! -d Runtime ]]; then ./build.sh; fi
./verify-runtime.sh || { echo "Runtime differs from pinned sources. Run ./build.sh first." >&2; exit 1; }
./check.sh
mkdir -p dist
archive="omarchy-god-tools-$(jq -r .version manifest.json).tar.gz"
tar -czf "dist/$archive" --transform='s,^,omarchy-god-tools/,' \
  BarWidget.qml Reply.js manifest.json i18n Engine Runtime LICENSE README.md preview.webp assets \
  io.github.parkerrdev.godtools.desktop build.sh verify-runtime.sh runtime.sha256 install.sh check.sh package.sh tests
(cd dist && sha256sum "$archive" > "$archive.sha256")
echo "$PWD/dist/$archive"
