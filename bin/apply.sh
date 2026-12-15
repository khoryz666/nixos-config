#!/usr/bin/env bash
# Super+Shift+S: show what changed, commit it, build it, push it and switch
# this machine to it. A failed build undoes the commit, so main never gets a
# config that does not build. Nothing reaches GitHub or the running system
# otherwise.
set -euo pipefail

repo="$HOME/nixos-config"
cd "$repo"
host=$(cat /etc/hostname 2>/dev/null || uname -n)

# A fresh install's checkout has no history until it is linked to GitHub at
# login. A commit before that would start a separate history that cannot push.
if [ -e .git/adopt ]; then
    checkout
    if [ -e .git/adopt ]; then
        echo "$repo is not linked to GitHub yet. Connect to the internet and try again." >&2
        exit 1
    fi
fi

# Private keys and common token formats must never reach the public repo.
leaks_secret() {
    local hits
    hits=$(git diff --cached -U0 | grep -cE -- '^\+.*(-----BEGIN [A-Z ]*PRIVATE KEY-----|ghp_[A-Za-z0-9]{30,}|github_pat_[A-Za-z0-9_]{30,}|gho_[A-Za-z0-9]{30,}|sk-ant-[A-Za-z0-9_-]{20,}|sk-[A-Za-z0-9]{40,}|AKIA[0-9A-Z]{16}|xox[baprs]-[A-Za-z0-9-]{10,})' || true)
    [ "$hits" -gt 0 ]
}

# Put local commits on top of what the other machine pushed, so the push below
# fast-forwards and this build includes its changes.
sync() {
    git fetch -q origin main || return 0 # offline: build what is here, push retries next time
    git --no-pager log --oneline HEAD..origin/main | sed 's/^/From GitHub: /'
    git rebase -q origin/main && return 0
    git rebase --abort
    echo "Your changes conflict with ones pushed from another machine. Run 'git pull --rebase' in $repo, fix the conflicts, then press Super+Shift+S again." >&2
    exit 1
}

build() {
    sync
    echo "Building..."
    nixos-rebuild build --flake "$repo#$host"
}

if [ -z "$(git status --porcelain)" ]; then
    echo "No changes in $repo."
    build
else
    git add -A
    git --no-pager diff --cached
    git --no-pager diff --cached --stat
    printf '\nCommit these changes, build them, push and switch? [y/N] '
    read -r answer || answer=
    case "${answer:-}" in y | Y) ;; *) git reset -q; echo "Stopped."; exit 0 ;; esac
    if leaks_secret; then
        git reset -q
        echo "Refused: the changes look like they contain a key or token." >&2
        exit 1
    fi
    git commit -q -m "config: $host $(date +%F\ %H:%M)"
    if ! build; then
        git reset -q --soft HEAD^
        echo "Build failed; the commit was undone and nothing was pushed." >&2
        exit 1
    fi
fi

# Also retries commits whose push failed on an earlier run. Both paths above built them.
if [ -n "$(git rev-list origin/main..HEAD 2>/dev/null)" ]; then
    git push -q origin main || echo "Push failed; the commits stay on this machine until the next Super+Shift+S." >&2
fi

echo "Switching..."
sudo nixos-rebuild switch --flake "$repo#$host"
