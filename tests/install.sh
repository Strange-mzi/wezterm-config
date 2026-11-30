#!/bin/sh
set -eu
root=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
temporary=$(mktemp -d)
trap 'rm -rf "$temporary"' EXIT HUP INT TERM
export XDG_CONFIG_HOME="$temporary/config with spaces' ]=]"
export WEZTERM_ENTRYPOINT=$temporary/profile/.wezterm.lua
mkdir -p "$XDG_CONFIG_HOME/wezterm"
mkdir -p "$(dirname -- "$WEZTERM_ENTRYPOINT")"
printf 'original config\n' > "$XDG_CONFIG_HOME/wezterm/wezterm.lua"
printf 'return { font_size = 15 }\n' > "$XDG_CONFIG_HOME/wezterm/wezterm.local.lua"
printf 'old home config\n' > "$WEZTERM_ENTRYPOINT"
sh "$root/install.sh"
cmp "$root/wezterm.lua" "$XDG_CONFIG_HOME/wezterm/wezterm.lua"
cmp "$root/devices.lua" "$XDG_CONFIG_HOME/wezterm/devices.lua"
backups=$(find "$XDG_CONFIG_HOME/wezterm" -name 'wezterm.lua.bak.*' -type f)
test "$(printf '%s\n' "$backups" | wc -l | tr -d ' ')" = 1
test "$(cat "$backups")" = 'original config'
entry_backups=$(find "$(dirname -- "$WEZTERM_ENTRYPOINT")" -name '.wezterm.lua.bak.*' -type f)
test "$(cat "$entry_backups")" = 'old home config'
sh "$root/install.sh"
test "$(find "$XDG_CONFIG_HOME/wezterm" -name 'wezterm.lua.bak.*' -type f | wc -l | tr -d ' ')" = 1
test "$(cat "$XDG_CONFIG_HOME/wezterm/wezterm.local.lua")" = 'return { font_size = 15 }'
test "$(find "$(dirname -- "$WEZTERM_ENTRYPOINT")" -name '.wezterm.lua.bak.*' -type f | wc -l | tr -d ' ')" = 1
if command -v lua5.4 >/dev/null 2>&1; then
    (cd "$root" && lua5.4 tests/check.lua "$WEZTERM_ENTRYPOINT")
fi
XDG_CONFIG_HOME=$temporary/fresh WEZTERM_ENTRYPOINT=$temporary/fresh-profile/.wezterm.lua sh "$root/install.sh"
cmp "$root/wezterm.local.example.lua" "$temporary/fresh/wezterm/wezterm.local.lua"
test -f "$temporary/fresh-profile/.wezterm.lua"
printf 'PASS: legacy entry migration, backup, repeated install, local settings, fresh installation\n'
