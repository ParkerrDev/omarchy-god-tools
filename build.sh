#!/usr/bin/env bash
# Assemble the offline runtime from matching HEMU and HolyC-wasm checkouts.
set -euo pipefail
cd "$(dirname "$0")"
machine=470e2f7312d33caafc24a05456a1859234dc74b0
compiler=41b03be27d8e6b493ba905c2322fdea190b607c5
stage=$(mktemp -d)
trap 'rm -r "$stage"' EXIT
checkout() {
  local name=$1 ref=$2 dest=$stage/$1
  mkdir "$dest"
  if git -C "../$name" cat-file -e "$ref^{commit}" 2>/dev/null; then
    git -C "../$name" archive "$ref" | tar -x -C "$dest"
  else
    git -C "$dest" init -q -b master
    git -C "$dest" fetch --depth=1 "https://github.com/ParkerrDev/$name.git" "$ref"
    git -C "$dest" checkout -q --detach "$ref"
  fi
}
checkout HEMU "$machine"
checkout HolyC-wasm "$compiler"
export HEMU_ROOT="$stage/HEMU"
src="$stage/HolyC-wasm"
kern=Apps/HEMU/Kernel
out="$stage/Runtime"
mkdir -p "$out/$kern" "$out/src/runtime"
node "$src/$kern/Build.mjs" "$out/build"
rm "$out"/build/hemu-smp.{wasm,json}
cp "$HEMU_ROOT"/{live.bin.gz,stock.json,stock.disk,templeos-hd.qcow2.gz} "$out/"
cp "$src/$kern"/{Host,Jit,GuestExec,KeyQueue,Paths,QCow2,Stock,Ram,Snapshot,CoreBus,GuestPatch}.js "$src/$kern/JitCore.wasm" "$out/$kern/"
# Include the HEMU host and its imported modules, without the browser compiler.
while read -r _ file; do
  case "$file" in
    ./src/*.js) install -Dm644 "$src/$file" "$out/$file" ;;
  esac
done <runtime.sha256
echo '{"type":"module"}' > "$out/package.json"
./verify-runtime.sh "$out"
if [[ -d Runtime ]]; then mv Runtime "$stage/previous"; fi
mv "$out" .
