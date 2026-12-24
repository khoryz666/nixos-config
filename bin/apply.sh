#!/usr/bin/env bash
# Win+Shift+S: save from a terminal, with the full diff.
#
# INTENT
# - The way out when the desktop panels are broken. A bad edit to the panel code
#   must be fixable without the panel, so this needs only a terminal.
# - Holds no logic of its own. Everything after the question is bin/save.sh.
set -euo pipefail

cd "$HOME/nixos-config"
if [ -z "$(git status --porcelain)" ]; then
    echo "No changes. Finishing the last save, if it needs it."
    exec save run
fi
git --no-pager diff HEAD
git status --short
printf '\nName this save, or press Enter to stop: '
read -r name || name=
[ -n "$name" ] || { echo "Stopped."; exit 0; }
exec save run --name "$name"
