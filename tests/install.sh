#!/bin/sh
set -eu
root=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
temporary=$(mktemp -d)
trap 'rm -rf "$temporary"' EXIT HUP INT TERM
export XDG_CONFIG_HOME=$temporary/config
mkdir -p "$XDG_CONFIG_HOME/wezterm"
printf 'original config\n' > "$XDG_CONFIG_HOME/wezterm/wezterm.lua"
printf 'return { font_size = 15 }\n' > "$XDG_CONFIG_HOME/wezterm/wezterm.local.lua"
sh "$root/install.sh"
cmp "$root/wezterm.lua" "$XDG_CONFIG_HOME/wezterm/wezterm.lua"
backups=$(find "$XDG_CONFIG_HOME/wezterm" -name 'wezterm.lua.bak.*' -type f)
test "$(printf '%s\n' "$backups" | wc -l | tr -d ' ')" = 1
test "$(cat "$backups")" = 'original config'
sh "$root/install.sh"
test "$(find "$XDG_CONFIG_HOME/wezterm" -name 'wezterm.lua.bak.*' -type f | wc -l | tr -d ' ')" = 1
test "$(cat "$XDG_CONFIG_HOME/wezterm/wezterm.local.lua")" = 'return { font_size = 15 }'
XDG_CONFIG_HOME=$temporary/fresh sh "$root/install.sh"
cmp "$root/wezterm.local.example.lua" "$temporary/fresh/wezterm/wezterm.local.lua"
printf 'PASS: backup, repeat installation, local settings preservation, fresh installation\n'
