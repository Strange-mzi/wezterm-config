#!/bin/sh
set -eu

source_dir=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
config_dir=${XDG_CONFIG_HOME:-"$HOME/.config"}/wezterm
entry_point=${WEZTERM_ENTRYPOINT:-"$HOME/.wezterm.lua"}
source_file=$source_dir/wezterm.lua
example_file=$source_dir/wezterm.local.example.lua
devices_file=$source_dir/devices.lua
test -f "$source_file"
test -f "$example_file"
test -f "$devices_file"
mkdir -p "$config_dir"
destination=$config_dir/wezterm.lua
if [ "$entry_point" = "$destination" ]; then
    printf 'Entry point must be separate from installed wezterm.lua\n' >&2
    exit 1
fi

install_file() (
    input_file=$1
    output_file=$2
    if cmp -s "$input_file" "$output_file"; then exit 0; fi
    mkdir -p "$(dirname -- "$output_file")"
    if [ -e "$output_file" ] || [ -L "$output_file" ]; then
        backup=$output_file.bak.$(date +%Y%m%d-%H%M%S).$$
        cp -p "$output_file" "$backup"
        printf 'Backup: %s\n' "$backup"
    fi
    temporary=$(mktemp "$(dirname -- "$output_file")/.wezterm.lua.XXXXXX")
    trap 'rm -f "$temporary"' EXIT HUP INT TERM
    cp "$input_file" "$temporary"
    chmod 644 "$temporary"
    mv -f "$temporary" "$output_file"
)

install_file "$devices_file" "$config_dir/devices.lua"
install_file "$source_file" "$destination"
if [ ! -e "$config_dir/wezterm.local.lua" ]; then
    cp "$example_file" "$config_dir/wezterm.local.lua"
fi

# Lua long strings preserve paths with spaces, quotes, and backslashes.
equals='='
while :; do
    case "$config_dir" in
        *"]${equals}]"*) equals="${equals}=" ;;
        *) break ;;
    esac
done
loader=$(mktemp)
trap 'rm -f "$loader"' EXIT HUP INT TERM
cat > "$loader" <<EOF
-- Managed entry point; edit wezterm.local.lua in the installed directory.
local wezterm = require 'wezterm'
local config_dir = [${equals}[${config_dir}]${equals}]
local config_file = config_dir .. '/wezterm.lua'
wezterm.add_to_config_reload_watch_list(config_file)
return assert(loadfile(config_file))(config_dir)
EOF
install_file "$loader" "$entry_point"
printf 'Installed: %s\nEntry point: %s\nDevice settings: %s\n' "$destination" "$entry_point" "$config_dir/wezterm.local.lua"
