#!/usr/bin/env bash
# open-note FILE: open a Markdown file in Obsidian, with the right settings.
#
# INTENT
# - Files in ~/Documents/blog open in the blog vault, with its plugins. All
#   others open in ~/Documents, which has plain settings.
# - A file outside every vault goes to the Obsidian window used last, which may
#   be the blog. So the right vault comes to the front first. niri does that,
#   because a Wayland app cannot focus itself.
set -euo pipefail

file=$(realpath -- "${1:?which file?}")
vault=$HOME/Documents
case "$file" in "$vault"/blog/*) vault=$vault/blog ;; esac

# A running Obsidian reads only the last path it is given; a new one reads both.
if pgrep -u "$UID" -f '/obsidian/app\.asar' >/dev/null; then
    obsidian "$vault"
    for _ in {1..50}; do
        id=$(niri msg --json windows 2>/dev/null | jq -r --arg vault "${vault##*/}" \
            'first(.[] | select(.title // "" | test("(^| - )" + $vault + " - Obsidian")) | .id) // empty' || true)
        [ -z "$id" ] || break
        sleep 0.1
    done
    [ -z "$id" ] || niri msg action focus-window --id "$id"
    sleep 0.3 # Obsidian has to notice the focus
fi
exec obsidian "$vault" "$file"
