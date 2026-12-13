#!/usr/bin/env bash
# Match every regular file against the inventory committed with the sources.
set -euo pipefail
cd "$(dirname "$0")"
inventory=$PWD/runtime.sha256
runtime=${1:-Runtime}
[[ -d $runtime && ! -L $runtime ]]
cd "$runtime"
[[ -z $(find . ! -type f ! -type d -print -quit) ]]
actual=$(mktemp)
trap 'rm -f "$actual"' EXIT
find . -type f -print0 | LC_ALL=C sort -z | xargs -0 sha256sum > "$actual"
cmp -s "$inventory" "$actual"
