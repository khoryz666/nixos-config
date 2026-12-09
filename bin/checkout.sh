#!/usr/bin/env bash
# At login: attach ~/nixos-config to GitHub history. home.nix creates the
# checkout as a copy of the flake this machine was built from, without .git.
set -euo pipefail

repo="$HOME/nixos-config"
cd "$repo"

[ -e .git/adopt ] || exit 0
git fetch -q origin main || exit 0 # offline; try again next login

rev=$(cat .git/adopt)
git cat-file -e "$rev^{commit}" 2>/dev/null || rev=origin/main
git reset -q "$rev"
git branch -q --set-upstream-to=origin/main main 2>/dev/null || true
rm .git/adopt
