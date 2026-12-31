#!/usr/bin/env bash
# day-night light|dark|auto: switch day/night together across Noctalia, wallpaper,
# logo and OBS. Noctalia's [hooks] set DAY_NIGHT_HOOK=1 so sunrise/sunset keeps mode = "auto".
set -euo pipefail

hook=${DAY_NIGHT_HOOK:-0}
mode=${1:-}
config="${XDG_CONFIG_HOME:-$HOME/.config}"
mkdir -p "$config/noctalia"
mode_file="$config/noctalia/mode.toml"
# Serialize manual switches and the hook they trigger so logo.png and OBS ini never race.
exec 9> "${XDG_RUNTIME_DIR:-/tmp}/day-night.lock"
flock 9

write_if_changed() {
    local file=$1 content=$2 tmp
    if [ ! -f "$file" ] || [ "$(cat "$file")" != "$content" ]; then
        tmp=$(mktemp "${file}.tmp.XXXXXX")
        printf '%s\n' "$content" > "$tmp"
        mv -f "$tmp" "$file"
    fi
}

case "$mode" in
    light | dark)
        if [ "$hook" != 1 ]; then
            write_if_changed "$mode_file" "# Written by day-night.
[theme]
mode = \"$mode\""
        fi
        ;;
    auto)
        [ "$hook" != 1 ] || { echo "day-night light | dark" >&2; exit 2; }
        rm -f "$mode_file"
        # Wait briefly for Noctalia to reload auto mode, then sync wallpaper/logo/OBS to it.
        if command -v noctalia >/dev/null 2>&1; then
            sleep 0.3
            mode=$(noctalia msg theme-mode-get 2>/dev/null || true)
        fi
        case "$mode" in light | dark) ;; *) exit 0 ;; esac
        ;;
    *)
        echo "day-night light | dark | auto" >&2
        exit 2
        ;;
esac

# The logo and the wallpaper. Noctalia keeps a picture by its path, so the path must
# change, not the file. This second config file is outside the repo, so that a sunset is not
# an unsaved change.
write_if_changed "$config/noctalia/logo.toml" "# Written by day-night.
[shell]
avatar_path = \"~/nixos-config/logo/$mode.svg\"
[wallpaper.default]
path = \"~/.local/share/wallpaper-$mode.jpg\""

# The login screen cannot read the home folder. AccountsService keeps a copy for
# it, under a name without .svg, so it must be a PNG to be recognised.
png="${XDG_RUNTIME_DIR:-/tmp}/logo.png"
{ resvg --width 256 --height 256 "$HOME/nixos-config/logo/$mode.svg" "$png" \
    && busctl call org.freedesktop.Accounts "/org/freedesktop/Accounts/User$(id -u)" \
        org.freedesktop.Accounts.User SetIconFile s "$png"
} || echo "day-night: the login screen keeps its old picture" >&2

# OBS cannot follow the system. It reads this at its next start.
obs="$config/obs-studio/user.ini"
theme=com.obsproject.Yami.Original
[ "$mode" = dark ] || theme=com.obsproject.Yami.Light
mkdir -p "${obs%/*}"
touch "$obs"
grep -q '^\[Appearance\]' "$obs" || printf '\n[Appearance]\n' >> "$obs"
sed -i -e '/^\[Appearance\]/,/^\[/{/^Theme=/d}' -e "/^\[Appearance\]/a Theme=$theme" "$obs"
