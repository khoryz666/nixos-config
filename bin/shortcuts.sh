#!/usr/bin/env bash
# Every keyboard shortcut, read from the live niri config, in a searchable list
# (type to search). Super+Shift+/ and Settings > Keyboard shortcuts open it.
set -euo pipefail

config="${XDG_CONFIG_HOME:-$HOME/.config}/niri/config.kdl"

# One "keys<TAB>what it does" line per bind in the binds block. The text is the
# bind's hotkey-overlay-title, else its trailing comment, else its action.
list() {
    awk '
        /^binds[[:space:]]*\{/ { inside = 1; next }
        inside && /^\}/ { inside = 0 }
        !inside || /^[[:space:]]*(\/\/|\/-)/ || !/\{.*\}/ { next }
        {
            keys = $1
            gsub(/Mod\+/, "Super+", keys); gsub(/\+/, " + ", keys)
            what = ""
            if (match($0, /hotkey-overlay-title="[^"]*"/))
                what = substr($0, RSTART + 22, RLENGTH - 23)
            else if (match($0, /\}[[:space:]]*\/\/.*/))
                what = substr($0, RSTART + 1)
            if (what == "") {
                match($0, /\{[^}]*\}/)
                what = substr($0, RSTART + 1, RLENGTH - 2)
                sub(/^[[:space:]]+/, "", what); sub(/;?[[:space:]]*$/, "", what)
                sub(/^spawn(-sh)? /, "open ", what)
                gsub(/"/, "", what); gsub(/-/, " ", what)
            }
            sub(/^[[:space:]]*\/\/[[:space:]]*/, "", what)
            printf "%s\t%s\n", keys, what
        }
    ' "$config"
}

if [ "${1:-}" = --print ]; then list; exit 0; fi

list | tr '\t' '\n' | zenity --list --title "Keyboard shortcuts" --width 640 --height 720 \
    --text "Super is the Windows key. Type to search." \
    --column Keys --column "What it does" >/dev/null || true
