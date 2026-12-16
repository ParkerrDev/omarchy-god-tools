#!/usr/bin/env bash
# Start without the packaged runtime or sibling repositories.
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
mkdir "$work/source"
cp build.sh verify-runtime.sh runtime.sha256 "$work/source/"
"$work/source/build.sh"
for module in disk hemu; do
  file="Runtime/build/$module.wasm"
  cmp "$file" "$work/source/$file"
  sha256sum "$file"
done
./verify-runtime.sh "$work/source/Runtime"
diff -qr Runtime "$work/source/Runtime"
