#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
omarchy plugin validate "$PWD"
./verify-runtime.sh
for file in *.sh tests/*.sh; do bash -n "$file"; done
if command -v shellcheck >/dev/null; then shellcheck ./*.sh tests/*.sh; fi
if command -v desktop-file-validate >/dev/null; then desktop-file-validate ./*.desktop; fi
for file in Engine/*.mjs Reply.js; do node --check "$file"; done
tests/installer.sh
node --test tests/*.mjs
