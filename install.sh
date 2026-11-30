#!/bin/sh
set -eu

source_dir=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
config_dir=${XDG_CONFIG_HOME:-"$HOME/.config"}/wezterm
source_file=$source_dir/wezterm.lua
example_file=$source_dir/wezterm.local.example.lua
test -f "$source_file"
test -f "$example_file"
mkdir -p "$config_dir"
destination=$config_dir/wezterm.lua

if ! cmp -s "$source_file" "$destination"; then
    if [ -e "$destination" ] || [ -L "$destination" ]; then
        backup=$destination.bak.$(date +%Y%m%d-%H%M%S).$$
        cp -p "$destination" "$backup"
        printf 'Backup: %s\n' "$backup"
    fi
    temporary=$(mktemp "$config_dir/.wezterm.lua.XXXXXX")
    trap 'rm -f "$temporary"' EXIT HUP INT TERM
    cp "$source_file" "$temporary"
    chmod 644 "$temporary"
    mv -f "$temporary" "$destination"
    trap - EXIT HUP INT TERM
fi

if [ ! -e "$config_dir/wezterm.local.lua" ]; then
    cp "$example_file" "$config_dir/wezterm.local.lua"
fi
printf 'Installed: %s\nDevice settings: %s\n' "$destination" "$config_dir/wezterm.local.lua"
