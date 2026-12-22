#!/usr/bin/env bash
# At login: attach ~/nixos-config to GitHub history. home.nix creates the
# checkout as a copy of the flake this machine was built from, without .git.
set -euo pipefail

repo="$HOME/nixos-config"
cd "$repo"

[ -e .git/adopt ] || exit 0
git fetch -q origin main || exit 0 # offline; try again next login

rev=$(cat .git/adopt)
if ! git cat-file -e "$rev^{commit}" 2>/dev/null; then
    # The build's commit is not on GitHub, so files that differ from origin/main
    # show as local edits, some of which may undo newer work there.
    rev=origin/main
    msg="$repo was built from a commit GitHub does not have. Check the diff at the next Win+Shift+S: it may undo newer changes."
    echo "$msg" >&2
    notify-send --app-name nixos-config "Check ~/nixos-config" "$msg" || true
fi
git reset -q "$rev"
git branch -q --set-upstream-to=origin/main main 2>/dev/null || true
rm .git/adopt
