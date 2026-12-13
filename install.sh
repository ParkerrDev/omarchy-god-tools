#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
id=io.github.parkerrdev.godtools
config=${XDG_CONFIG_HOME:-$HOME/.config}
plugins=$config/omarchy/plugins
target=$plugins/$id
bindings=$config/hypr/bindings.lua
apps=${XDG_DATA_HOME:-$HOME/.local/share}/applications
state=${XDG_STATE_HOME:-$HOME/.local/state}/omarchy-god-tools
launcher=$apps/$id.desktop
icon=${XDG_DATA_HOME:-$HOME/.local/share}/icons/hicolor/scalable/apps/$id.svg
unit=$config/systemd/user/$id.service
fail() { echo "God Tools: $*" >&2; exit 1; }

case ${1:-install} in
  install|uninstall) action=${1:-install} ;;
  *) fail "Usage: ./install.sh [install|uninstall]" ;;
esac
[[ -f $bindings ]] || fail "Omarchy with Lua keybindings is required"
errors=$(hyprctl configerrors)
[[ -z $errors ]] || fail "Resolve the existing Hyprland configuration errors first"
live=$(hyprctl binds -j)
jq -e 'type == "array"' <<<"$live" >/dev/null
omarchy-shell shell listPlugins >/dev/null
mkdir -p "$state"
backup=$(mktemp -d "$state/backup.XXXXXXXX")
cp -p "$bindings" "$backup/bindings.lua"
if [[ -f $config/omarchy/shell.json ]]; then cp -p "$config/omarchy/shell.json" "$backup/"; fi
echo "Saved the previous configuration in $backup"

# Update only the lines we added. Recheck the live compositor after a reload.
apply_bindings() {
  cmp -s "$backup/new.lua" "$bindings" && return 0
  cmp -s "$backup/bindings.lua" "$bindings" || fail "Bindings changed during setup. Run again"
  cat "$backup/new.lua" > "$bindings"
  if ! hyprctl reload >/dev/null || ! errors=$(hyprctl configerrors) || [[ -n $errors ]]; then
    cat "$backup/bindings.lua" > "$bindings"
    hyprctl reload >/dev/null
    hyprctl configerrors
    fail "Restored the original bindings. ${errors:-Reload failed}"
  fi
}

# Omarchy owns its Git checkout. Run from it directly and keep it updatable.
in_place=false
if [[ $PWD -ef $target && -d $target/.git && ! -L $target ]]; then
  in_place=true
elif [[ -e $target || -L $target ]]; then
  [[ -f $target/.god-tools-install && ! -L $target ]] || fail "An unmanaged plugin already exists at $target"
fi
if [[ -e $unit ]] && ! grep -qx "# Written by God Tools" "$unit"; then
  fail "An unrelated service uses $unit"
fi
owns_launcher() {
  cmp -s "$launcher" "$id.desktop" ||
    sed "s/^Icon=$id\$/Icon=accessories-dictionary/" "$id.desktop" | cmp -s "$launcher" -
}
if [[ $action == uninstall ]]; then
  # Stopping saves TempleOS. The save stays in ~/.local/share/omarchy-god-tools.
  if [[ -e $unit ]]; then
    systemctl --user disable --now "$id.service" >/dev/null 2>&1 || true
    mv "$unit" "$backup/"
    systemctl --user daemon-reload
  fi
  if [[ -s $state/keys ]]; then
    awk 'NR==FNR {owned[$0]=1;next} !($0 in owned)' "$state/keys" "$bindings" > "$backup/new.lua"
    apply_bindings
    mv "$state/keys" "$backup/"
  fi
  if owns_launcher; then mv "$launcher" "$backup/"; fi
  if cmp -s "$icon" assets/icon.svg; then mv "$icon" "$backup/"; fi
  if $in_place; then
    omarchy plugin disable "$id"
  elif [[ -d $target ]]; then
    omarchy plugin remove "$id" --yes
  fi
  exit 0
fi

if [[ -e $icon ]] && ! cmp -s "$icon" assets/icon.svg && ! cmp -s "$icon" "$state/icon.svg"; then
  fail "An unrelated icon uses $icon"
fi
if [[ -e $launcher ]] && ! owns_launcher; then fail "An unrelated launcher uses $launcher"; fi
for tool in node qs jq omarchy flock; do command -v "$tool" >/dev/null || fail "Missing $tool"; done
node -e 'const [a,b]=process.versions.node.split(".").map(Number);process.exit(a<22||a===22&&b<19?1:0)' || fail "Install Node.js 22.19 or newer"
command -v pw-play >/dev/null || echo "Install pipewire-audio for speaker sound" >&2
if [[ ! -d Runtime ]]; then ./build.sh; fi
./verify-runtime.sh || { echo "Runtime differs from pinned sources. Run ./build.sh first." >&2; exit 1; }
omarchy plugin validate "$PWD"
mkdir -p "$plugins" "$apps"
if $in_place; then
  engine=$target/Engine
else
  stage=$(mktemp -d "$plugins/.godtools.XXXXXXXX")
  # Qt caches both the component URL and its directory listing in a running bar.
  # Give changed QML a fresh directory so upgrades do not keep old IPC handlers.
  release="release_$(sha256sum manifest.json BarWidget.qml Reply.js i18n/*.json Engine/* | sha256sum | cut -c1-16)"
  mkdir "$stage/$release"
  cp -a BarWidget.qml Reply.js i18n Engine Runtime "$stage/$release/"
  cp -a LICENSE README.md preview.webp assets "$stage/"
  jq --arg widget "$release/BarWidget.qml" '.entryPoints.barWidget = $widget' manifest.json > "$stage/manifest.json"
  touch "$stage/.god-tools-install"
  omarchy plugin validate "$stage"
  engine=$target/$release/Engine
fi

# Snapshot the files we change separately from the user's saved TempleOS.
# The marketplace checkout itself belongs to Omarchy and is never moved.
shell_config=$config/omarchy/shell.json
files=("$launcher" "$icon" "$state/icon.svg" "$unit" "$state/keys")
for i in "${!files[@]}"; do
  file=${files[i]}
  if [[ -e $file || -L $file ]]; then cp -a "$file" "$backup/file-$i"; fi
done
was_active=false
was_enabled=false
if [[ -e $unit ]]; then
  if systemctl --user is-active --quiet "$id.service"; then was_active=true; fi
  if systemctl --user is-enabled --quiet "$id.service"; then was_enabled=true; fi
fi
switched=false
bar_changed=false
files_changed=false
activation=false
bindings_changed=false
restore_file() {
  local file=$1 prior=$2
  if [[ -e $prior || -L $prior ]]; then
    cp -a --remove-destination "$prior" "$file"
  elif [[ -e $file || -L $file ]]; then
    mv "$file" "$prior.failed"
  fi
}

rollback() {
  local status=$? i
  trap - EXIT
  set +e
  echo "Setup failed. Restoring the previous installation from $backup" >&2
  if $activation; then
    systemctl --user stop "$id.service"
    if ! $was_enabled; then systemctl --user disable "$id.service"; fi
  fi
  if $bindings_changed && cmp -s "$bindings" "$backup/new.lua"; then
    cat "$backup/bindings.lua" > "$bindings"
    hyprctl reload >/dev/null
    hyprctl configerrors
  fi
  if $files_changed; then
    for i in "${!files[@]}"; do restore_file "${files[i]}" "$backup/file-$i"; done
  fi
  if $switched && [[ -d $target ]]; then mv "$target" "$backup/failed"; fi
  if ! $in_place && [[ -d $stage ]]; then mv "$stage" "$backup/staged"; fi
  if [[ -d $backup/plugin ]]; then mv "$backup/plugin" "$target"; fi
  if $bar_changed; then
    if [[ ! -e $backup/shell.after ]] || cmp -s "$shell_config" "$backup/shell.after"; then
      if [[ -f $backup/shell.json && -L $shell_config ]]; then
        cat "$backup/shell.json" > "$shell_config"
      else
        restore_file "$shell_config" "$backup/shell.json"
      fi
    else
      echo "Shell settings changed during setup. Kept the newer file." >&2
    fi
  fi
  omarchy-shell shell rescanPlugins >/dev/null
  if $bar_changed; then omarchy-shell shell reloadConfig >/dev/null; fi
  if $files_changed; then systemctl --user daemon-reload; fi
  if $was_enabled && $activation; then systemctl --user enable "$id.service"; fi
  if $was_active; then systemctl --user start "$id.service"; fi
  exit "$status"
}

# Stop before the switch so the old engine finishes its last save.
trap rollback EXIT
if [[ -e $unit ]]; then systemctl --user stop "$id.service"; fi
if ! $in_place; then
  if [[ -d $target ]]; then mv "$target" "$backup/plugin"; fi
  mv "$stage" "$target"
  switched=true
fi
omarchy-shell shell rescanPlugins >/dev/null
bar_changed=true
omarchy bar put "$id" --section right --index 1
if [[ -f $shell_config ]]; then cp -p "$shell_config" "$backup/shell.after"; fi
# Probe the live widget without opening a panel or launching the browser.
ready() {
  timeout 2s qs ipc -p "${OMARCHY_PATH:-/usr/share/omarchy}/shell" show 2>/dev/null |
    awk -v id="$id" '
      $1 == "target" { ours = $2 == id }
      ours && $1 == "function" { methods[$2] = 1 }
      END { exit !(methods["word():"] && methods["passage():"] && methods["web():"]) }'
}
deadline=$((SECONDS + 15))
until ready; do
  if (( SECONDS >= deadline )); then
    fail "The bar did not load God Tools. Check omarchy plugin list"
  fi
  sleep .15
done
files_changed=true
install -Dm 644 assets/icon.svg "$icon"
install -m 644 assets/icon.svg "$state/icon.svg"
install -m 644 "$id.desktop" "$launcher"

# TempleOS runs in the background so the tools answer at once. It saves its
# memory and disk when it stops and starts again where it was.
mkdir -p "$(dirname "$unit")"
# Quote the argument, escape systemd specifiers and disable variable expansion.
daemon=$(jq -Rn --arg path "$engine/Daemon.mjs" '$path | gsub("%";"%%")')
cat > "$unit" <<UNIT
# Written by God Tools
[Unit]
Description=TempleOS for God Tools

[Service]
ExecStart=:/usr/bin/env node $daemon
Restart=on-failure
TimeoutStopSec=90

[Install]
WantedBy=default.target
UNIT
systemctl --user daemon-reload
activation=true
systemctl --user enable --now "$id.service" >/dev/null
systemctl --user is-active --quiet "$id.service" || fail "The user service did not start"

cp "$bindings" "$backup/new.lua"
touch "$state/keys" "$backup/additions"
bind_if_free() {
  local mods=$1 number=$2 key=$3 title=$4 command=$5 line
  line="o.bind(\"$key\", \"$title\", $command)"
  if grep -Fxq "$line" "$bindings"; then return; fi
  if jq -e --argjson m "$mods" --argjson n "$number" '
    any(.[]; .modmask == $m and
        ((.key | ascii_upcase) == ("F" + ($n | tostring)) or .keycode == (66 + $n)))
  ' <<<"$live" >/dev/null; then
    echo "Kept existing $key"
    if [[ -n ${6:-} ]]; then
      bind_if_free "$mods" "$6" "${key%F*}F$6" "$title" "$command"
    fi
    return 0
  fi
  printf '%s\n' "$line" >> "$backup/additions"
  echo "Added $key for $title"
}
bind_if_free 68 7 "SUPER + CTRL + F7" "God Tools" "{ panel = \"$id\" }"
bind_if_free 64 6 "SUPER + F6" "God Song" "{ ipc = \"$id.song\" }"
bind_if_free 65 6 "SUPER + SHIFT + F6" "God Doodle" "{ ipc = \"$id.doodle\" }"
bind_if_free 64 7 "SUPER + F7" "God Word" "{ ipc = \"$id.word\" }" 5
bind_if_free 65 7 "SUPER + SHIFT + F7" "God Passage" "{ ipc = \"$id.passage\" }" 5
bind_if_free 64 8 "SUPER + F8" "TempleOS Web" "{ ipc = \"$id.web\" }"
if [[ -s $backup/additions ]]; then
  if [[ -n $(tail -c1 "$bindings") ]]; then echo >> "$backup/new.lua"; fi
  cat "$backup/additions" >> "$backup/new.lua"
  bindings_changed=true
  apply_bindings
  cat "$backup/additions" >> "$state/keys"
fi
systemctl --user is-active --quiet "$id.service" || fail "The user service exited during setup"
trap - EXIT
echo "Open God Tools from the bar or search for it in Super+Space."
