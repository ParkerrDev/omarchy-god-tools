#!/usr/bin/env bash
# Substitute the desktop services and put all user files in a temporary home.
set -euo pipefail
cd "$(dirname "$0")/.."
root=$(mktemp -d)
trap 'rm -r "$root"' EXIT
export XDG_CONFIG_HOME="$root/config with spaces %h" XDG_DATA_HOME=$root/data XDG_STATE_HOME=$root/state
export PATH=$root/bin:$PATH
mkdir -p "$root/bin" "$XDG_CONFIG_HOME/hypr"
keys=$XDG_CONFIG_HOME/hypr/bindings.lua
printf '%s\n' 'o.bind("SUPER + F7", "Existing", "existing")' > "$keys"
cp "$keys" "$root/original"
cat > "$root/bin/hyprctl" <<'STUB'
#!/bin/bash
case $1 in
  configerrors) if [[ -f $XDG_CONFIG_HOME/fail ]]; then echo 'bad binding'; fi ;;
  reload) if [[ -f $XDG_CONFIG_HOME/trigger ]]; then mv "$XDG_CONFIG_HOME/trigger" "$XDG_CONFIG_HOME/fail"; fi ;;
  binds) cat "$XDG_CONFIG_HOME/live.json" ;;
  *) exit 1 ;;
esac
STUB
cat > "$root/bin/omarchy-shell" <<'STUB'
#!/bin/bash
echo closed
STUB
cat > "$root/bin/qs" <<'STUB'
#!/bin/bash
if [[ -e "$XDG_CONFIG_HOME/no-widget" ]]; then exit 1; fi
echo 'target io.github.parkerrdev.godtools'
echo '  function word(): void'
echo '  function passage(): void'
if [[ -f $XDG_CONFIG_HOME/stale ]]; then
  echo 'target unrelated'
  mv "$XDG_CONFIG_HOME/stale" "$XDG_CONFIG_HOME/stale-observed"
else
  touch "$XDG_CONFIG_HOME/ready"
fi
echo '  function web(): void'
STUB
cat > "$root/bin/omarchy" <<'STUB'
#!/bin/bash
case "$1 $2" in
  "bar put") echo '{"bar":"godtools"}' > "$XDG_CONFIG_HOME/omarchy/shell.json" ;;
  "plugin validate"|"plugin disable") ;;
  "plugin remove") mv "$XDG_CONFIG_HOME/omarchy/plugins/$3" "$(mktemp -d "$XDG_CONFIG_HOME/removed.XXXXXXXX")/" ;;
  *) exit 1 ;;
esac
STUB
cat > "$root/bin/systemctl" <<'STUB'
#!/bin/bash
echo "$*" >> "$XDG_CONFIG_HOME/systemctl.log"
active=$XDG_CONFIG_HOME/active
enabled=$XDG_CONFIG_HOME/enabled
case $2 in
  is-active) test -e "$active" ;;
  is-enabled) test -e "$enabled" ;;
  enable)
    touch "$enabled"
    if [[ $3 == --now ]]; then
      touch "$active"
      if [[ -f $XDG_CONFIG_HOME/no-service ]]; then exit 1; fi
    fi ;;
  disable) rm -f "$enabled"; if [[ $3 == --now ]]; then rm -f "$active"; fi ;;
  start) touch "$active" ;;
  stop) rm -f "$active" ;;
esac
STUB
chmod +x "$root/bin/"*
live=$XDG_CONFIG_HOME/live.json
echo '[{"key":"F7","modmask":64},{"key":"","keycode":72,"modmask":65}]' > "$live"
touch "$XDG_CONFIG_HOME/stale"
./install.sh >/dev/null
[[ -e $XDG_CONFIG_HOME/stale-observed && -e $XDG_CONFIG_HOME/ready ]]
installed=$XDG_CONFIG_HOME/omarchy/plugins/io.github.parkerrdev.godtools
entry=$(jq -r .entryPoints.barWidget "$installed/manifest.json")
[[ $entry == release_*/BarWidget.qml ]]
cmp BarWidget.qml "$installed/$entry"
icon=$root/data/icons/hicolor/scalable/apps/io.github.parkerrdev.godtools.svg
cmp assets/icon.svg "$icon"
# Upgrade the previous generic launcher icon without touching unrelated entries.
sed -i 's/^Icon=.*/Icon=accessories-dictionary/' "$root/data/applications/io.github.parkerrdev.godtools.desktop"
[[ $(wc -l < "$keys") == 6 ]]
grep -Fq '"SUPER + F5", "God Word"' "$keys"
grep -Fq '"SUPER + SHIFT + F7", "God Passage"' "$keys"
grep -Fq '"SUPER + F8", "TempleOS Web", { ipc = "io.github.parkerrdev.godtools.web" }' "$keys"
grep -Fq 'God Song' "$keys"
grep -Fq 'God Passage' "$keys"
grep -Fq 'God Tools' "$keys"
# TempleOS runs as a user service from this release, started now and at login.
unit=$XDG_CONFIG_HOME/systemd/user/io.github.parkerrdev.godtools.service
quoted=${installed//%/%%}
grep -Fqx "ExecStart=:/usr/bin/env node \"$quoted/${entry%/BarWidget.qml}/Engine/Daemon.mjs\"" "$unit"
grep -Fqx -e '--user enable --now io.github.parkerrdev.godtools.service' "$XDG_CONFIG_HOME/systemctl.log"
# Both the readiness timeout and a partial service activation restore the
# old widget, previous bar layout, launcher, unit and running state.
touch "$installed/previous"
echo '# previous unit' >> "$unit"
cp "$unit" "$root/prior.service"
bar=$XDG_CONFIG_HOME/omarchy/shell.json
echo '{"bar":"original"}' > "$bar"
cp "$bar" "$root/prior.json"
for fault in no-service no-widget; do
  touch "$XDG_CONFIG_HOME/$fault"
  if ./install.sh > "$root/log" 2>&1; then exit 1; fi
  grep -q 'Restoring the previous installation' "$root/log"
  rm "$XDG_CONFIG_HOME/$fault"
  [[ -f $installed/previous && -f $XDG_CONFIG_HOME/active && -f $XDG_CONFIG_HOME/enabled ]]
  cmp "$unit" "$root/prior.service"
  cmp "$bar" "$root/prior.json"
  grep -Fqx 'Icon=accessories-dictionary' "$root/data/applications/io.github.parkerrdev.godtools.desktop"
done
# A user who had stopped and disabled the old guest keeps that state too.
rm "$XDG_CONFIG_HOME/active" "$XDG_CONFIG_HOME/enabled"
touch "$XDG_CONFIG_HOME/no-service"
if ./install.sh > "$root/log" 2>&1; then exit 1; fi
rm "$XDG_CONFIG_HOME/no-service"
[[ ! -e $XDG_CONFIG_HOME/active && ! -e $XDG_CONFIG_HOME/enabled ]]
cmp "$unit" "$root/prior.service"
cmp "$bar" "$root/prior.json"
cp "$keys" "$root/first"
./install.sh >/dev/null
cmp "$root/first" "$keys"
echo 'local custom = true' | tee -a "$keys" >> "$root/original"
./install.sh uninstall >/dev/null
cmp "$root/original" "$keys"
[[ ! -e $root/data/applications/io.github.parkerrdev.godtools.desktop ]]
[[ ! -e $unit && ! -e $icon ]]
grep -Fqx -e '--user disable --now io.github.parkerrdev.godtools.service' "$XDG_CONFIG_HOME/systemctl.log"
# A failed first installation leaves no enabled unit or bar entry.
rm "$bar"
touch "$XDG_CONFIG_HOME/no-service"
if ./install.sh > "$root/log" 2>&1; then exit 1; fi
rm "$XDG_CONFIG_HOME/no-service"
[[ ! -e $installed && ! -e $unit && ! -e $bar && ! -e $icon ]]
[[ ! -e $XDG_CONFIG_HOME/active && ! -e $XDG_CONFIG_HOME/enabled ]]
cmp "$root/original" "$keys"
# Simulate an installed oracle and a user who already took F5 and F8.
echo '[{"key":"F7","modmask":64},{"key":"F7","modmask":65},{"key":"F5","modmask":64},{"key":"","keycode":74,"modmask":64}]' > "$live"
./install.sh >/dev/null
grep -Fq '"SUPER + SHIFT + F5", "God Passage"' "$keys"
if grep -Eq 'God Word|TempleOS Web' "$keys"; then exit 1; fi
./install.sh uninstall >/dev/null
cmp "$root/original" "$keys"
# In-place installs from omarchy plugin add retain Git metadata and local files.
mkdir -p "$installed/.git"
cp -a install.sh build.sh verify-runtime.sh runtime.sha256 manifest.json ./*.desktop BarWidget.qml assets Engine Runtime "$installed/"
touch "$installed/keep"
# Only files matching the pinned inventory may be installed.
echo changed >> "$installed/Runtime/package.json"
if "$installed/install.sh" > "$root/log" 2>&1; then exit 1; fi
grep -q 'Runtime differs' "$root/log"
[[ ! -e $unit && ! -e $icon ]]
cp Runtime/package.json "$installed/Runtime/"
touch "$installed/Runtime/extra"
if "$installed/verify-runtime.sh"; then exit 1; fi
mv "$installed/Runtime/extra" "$root/"
"$installed/install.sh" >/dev/null
grep -Fqx "ExecStart=:/usr/bin/env node \"$quoted/Engine/Daemon.mjs\"" "$unit"
"$installed/install.sh" uninstall >/dev/null
[[ -d $installed/.git && -f $installed/keep && ! -e $unit && ! -e $icon ]]
cmp "$root/original" "$keys"
mv "$installed" "$root/checkout"
touch "$XDG_CONFIG_HOME/trigger"
if ./install.sh > "$root/log" 2>&1; then exit 1; fi
grep -q 'Restored the original' "$root/log"
cmp "$root/original" "$keys"
[[ ! -e $installed && ! -e $unit && ! -e $icon && ! -e $XDG_CONFIG_HOME/active ]]
echo "Installer passed conflict, path quoting, upgrade, recovery and removal checks."
