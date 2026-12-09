#!/usr/bin/env bash
# Keeps ~/nixos-config and GitHub in step with this machine.
#   config-sync login  at login: adopt the repo's history, reinstall recorded
#                      tools that are missing, report a failed last push
#   config-sync push   at shutdown and from Settings: record installed
#                      software, commit everything, check that the system
#                      still evaluates, pull other machines' commits, push
# The repo is public, so a push that looks like it carries a secret is refused.
set -euo pipefail

repo="$HOME/nixos-config"
state="$repo/state"
status="$repo/.git/sync-status" # last push result, read at the next login
host=$(cat /etc/hostname 2>/dev/null || uname -n)
lock="${XDG_CACHE_HOME:-$HOME/.cache}/config-sync.lock"

# Only these dconf trees are recorded. A full dump of / would publish recent
# file paths, search history and app accounts to the public repo.
dconf_paths=(
    org/gnome/desktop/interface
    org/gnome/desktop/sound
    org/gnome/nautilus
    org/gtk/gtk4/settings/file-chooser
)

cd "$repo"

notify() { notify-send -a "System sync" "$@" 2>/dev/null || true; }

# The first copy comes from the Nix store without history (modules/home.nix),
# and .git/adopt names the commit it was built from. Once GitHub is reachable,
# attach the copy to that commit: edits made since stay as local changes, and
# newer upstream commits arrive through the normal rebase in push().
adopt() {
    local rev
    [ -e .git/adopt ] || return 0
    git fetch -q origin main || return 1
    rev=$(cat .git/adopt)
    git cat-file -e "$rev^{commit}" 2>/dev/null || rev=origin/main # built from an unpushed tree
    git reset -q "$rev"
    git branch -q --set-upstream-to=origin/main main 2>/dev/null || true
    rm .git/adopt
}

record() {
    mkdir -p "$state"
    { flatpak list --app --system --columns=application; flatpak list --app --user --columns=application; } 2>/dev/null \
        | sort -u > "$state/flatpaks.txt"
    { pipx list --short 2>/dev/null || true; } | awk '{print $1}' | sort -u > "$state/pipx.txt"
    { rustup toolchain list 2>/dev/null || true; } | awk '!/^no installed/ {print $1}' \
        | sed 's/-x86_64-unknown-linux-gnu$//' | sort -u > "$state/rustup.txt"
    dconf dump / | awk -v paths="$(printf '%s\n' "${dconf_paths[@]}")" '
        BEGIN { n = split(paths, list, "\n") }
        /^\[/ {
            section = substr($0, 2, length($0) - 2)
            keep = 0
            for (i = 1; i <= n; i++)
                if (section == list[i] || index(section, list[i] "/") == 1) { keep = 1; break }
        }
        keep' > "$state/dconf.ini" 2>/dev/null || true
}

# Reinstall what state/ lists but this machine lacks (a new computer, a reinstall).
restore() {
    local want
    if [ ! -e .git/dconf-restored ] && [ -s "$state/dconf.ini" ]; then
        dconf load / < "$state/dconf.ini" && touch .git/dconf-restored
    fi
    while read -r want; do
        [ -n "$want" ] || continue
        pipx list --short 2>/dev/null | grep -q "^$want " || pipx install -q "$want" || true
    done < "$state/pipx.txt"
    while read -r want; do
        [ -n "$want" ] || continue
        rustup toolchain list 2>/dev/null | grep -q "^$want" || rustup toolchain install "$want" --profile default || true
    done < "$state/rustup.txt"
    if [ -s "$state/rustup.txt" ] && ! rustup default >/dev/null 2>&1; then
        rustup default "$(head -1 "$state/rustup.txt")" || true
    fi
}

# Private keys and common token formats must never reach the public repo.
leaks_secret() {
    # grep -c reads all input: with grep -q, git diff could die of SIGPIPE and
    # pipefail would turn a match into "no secret".
    local hits
    hits=$(git diff --cached -U0 | grep -cE -- '^\+.*(-----BEGIN [A-Z ]*PRIVATE KEY-----|ghp_[A-Za-z0-9]{30,}|github_pat_[A-Za-z0-9_]{30,}|gho_[A-Za-z0-9]{30,}|sk-ant-[A-Za-z0-9_-]{20,}|sk-[A-Za-z0-9]{40,}|AKIA[0-9A-Z]{16}|xox[baprs]-[A-Za-z0-9-]{10,})' || true)
    [ "$hits" -gt 0 ]
}

push() {
    record
    # Without history yet there is nothing to commit onto; try again next time.
    adopt || { echo "offline: changes kept in ~/nixos-config" > "$status"; return 0; }
    git add -A
    if ! git diff --cached --quiet; then
        if leaks_secret; then
            git reset -q
            echo "refused: the changes contain something that looks like a key or token" > "$status"
            notify "Not saved" "Changes in ~/nixos-config look like they contain a secret. Nothing was committed."
            return 1
        fi
        git commit -q -m "auto: $host $(date +%F\ %H:%M)"
    fi
    git fetch -q origin main || { echo "offline: commits kept on this machine" > "$status"; return 0; }
    [ "$(git rev-list --count origin/main..main 2>/dev/null || echo 1)" -gt 0 ] || { echo "ok" > "$status"; return 0; }
    if ! git pull -q --rebase origin main; then
        git rebase --abort 2>/dev/null || true
        echo "not pushed: this machine and GitHub changed the same lines; merge them in ~/nixos-config" > "$status"
        return 1
    fi
    # Evaluate the rebased tree that will actually be pushed. A config that no
    # longer evaluates would break every machine's daily update.
    if ! nix eval --raw ".#nixosConfigurations.$host.config.system.build.toplevel.drvPath" >/dev/null 2>"$repo/.git/sync-eval.log"; then
        echo "not pushed: the configuration does not evaluate, see .git/sync-eval.log" > "$status"
        return 1
    fi
    if git push -q origin main; then
        echo "ok" > "$status"
    else
        echo "not pushed: GitHub refused the push (sign in with Welcome > GitHub)" > "$status"
        return 1
    fi
}

case "${1:-}" in
    login)
        adopt || true
        restore
        last=$(cat "$status" 2>/dev/null || echo ok)
        [ "$last" = ok ] || notify "Last sync did not finish" "$last"
        ;;
    push)
        # Shutdown and Settings can both start a push; only one may run.
        mkdir -p "$(dirname "$lock")"
        exec 9>"$lock"
        if flock -w 120 9; then
            push
        else
            echo "busy: another sync is still running" > "$status"
        fi
        ;;
    *) echo "usage: config-sync login|push" >&2; exit 2 ;;
esac
