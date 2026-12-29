#!/usr/bin/env bash
# day-night light|dark: the parts of the switch that Noctalia does not do itself.
# Noctalia calls it at its start and at sunrise and sunset, see [hooks] in
# noctalia/config.toml.
set -euo pipefail

mode=${1:-}
case "$mode" in light | dark) ;; *) echo "day-night light | dark" >&2; exit 2 ;; esac

# The logo and the wallpaper. Noctalia keeps a picture by its path, so the path must
# change, not the file. This second config file is outside the repo, so that a sunset is not
# an unsaved change.
config="${XDG_CONFIG_HOME:-$HOME/.config}"
mkdir -p "$config/noctalia"
wallpaper="wallpaper.png"
[ "$mode" = dark ] || wallpaper="wallpaper-light.png"
printf '# Written by day-night.\n[shell]\navatar_path = "~/nixos-config/logo/%s.svg"\n[wallpaper.default]\npath = "~/.local/share/%s"\n' \
    "$mode" "$wallpaper" > "$config/noctalia/logo.toml"

# The login screen cannot read the home folder. AccountsService keeps a copy for
# it, under a name without .svg, so it must be a PNG to be recognised.
png="${XDG_RUNTIME_DIR:-/tmp}/logo.png"
{ resvg --width 256 --height 256 "$HOME/nixos-config/logo/$mode.svg" "$png" \
    && busctl call org.freedesktop.Accounts "/org/freedesktop/Accounts/User$(id -u)" \
        org.freedesktop.Accounts.User SetIconFile s "$png"
} || echo "day-night: the login screen keeps its old picture" >&2

# Claude Code: its theme "custom:ayu" is Ayu Light or Ayu Dark. It reads the file
# again when it changes. Without the theme library there is nothing to do.
ayu="$HOME/.claude/plugins/marketplaces/claude-themes-library/themes/ayu/ayu-$mode/themes/ayu-$mode.json"
if [ -e "$ayu" ]; then
    mkdir -p "$HOME/.claude/themes"
    cp --no-preserve=mode "$ayu" "$HOME/.claude/themes/ayu.json"
fi

# OBS cannot follow the system. It reads this at its next start.
obs="$config/obs-studio/user.ini"
theme=com.obsproject.Yami.Original
[ "$mode" = dark ] || theme=com.obsproject.Yami.Light
mkdir -p "${obs%/*}"
touch "$obs"
grep -q '^\[Appearance\]' "$obs" || printf '\n[Appearance]\n' >> "$obs"
sed -i -e '/^\[Appearance\]/,/^\[/{/^Theme=/d}' -e "/^\[Appearance\]/a Theme=$theme" "$obs"
