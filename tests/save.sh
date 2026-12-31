#!/usr/bin/env bash
# Runs bin/save.sh in throwaway repositories, with stand-ins for Nix and root.
# The laptop is b. Needs jq and gitleaks. Run it by hand: bash tests/save.sh
set -euo pipefail

save="$(cd "$(dirname "$0")/.." && pwd)/bin/save.sh"
top=$(mktemp -d)
trap 'rm -rf "$top"' EXIT
export GIT_CONFIG_GLOBAL="$top/gitconfig" GIT_CONFIG_NOSYSTEM=1
git config --file "$GIT_CONFIG_GLOBAL" user.name test
git config --file "$GIT_CONFIG_GLOBAL" user.email test@example.com

# shellcheck disable=SC2016 # the stand-ins expand these, not this script
{
mkdir "$top/bin"
stub() { printf '#!/usr/bin/env bash\n%s\n' "$2" > "$top/bin/$1"; chmod +x "$top/bin/$1"; }
stub nix 'if [ "$1" = flake ]; then echo "{\"nodes\": {\"nixpkgs\": {\"locked\": {\"lastModified\": 1}}}}" > flake.lock; exit; fi
[ -z "${BUILD_SLOW:-}" ] || sleep 3
[ -z "${BUILD_EDITS:-}" ] || echo edited > "$BUILD_EDITS"
[ -z "${BUILD_FAILS:-}" ] || { echo "error: broken" >&2; exit 1; }; echo /nix/store/built'
stub system-switch 'exit "${SWITCH_CODE:-0}"'
stub pkexec '[ -z "${SHELL:-}" ] || [ "$SHELL" != /not/in/etc/shells ] || exit 127; exec "$@"'
stub checkout 'exit 0'
stub notify-send 'exit 0'
}
export PATH="$top/bin:$PATH"
export SHELL=/not/in/etc/shells # as a coding agent has it

# Two older commits, so that undoing one too many shows.
# fresh: a "GitHub", the laptop b, and a second clone a to edit GitHub with. Files f and g hold one line.
fresh() {
    rm -rf "$top"/{hub,a,b,state-*,run-*}
    git init -q --bare -b main "$top/hub"
    git clone -q "$top/hub" "$top/a" 2> /dev/null
    (
        cd "$top/a"
        git switch -q -c main 2> /dev/null || true
        git commit -q --allow-empty -m oldest && git commit -q --allow-empty -m older
        echo start | tee f > g
        echo '{"nodes": {"nixpkgs": {"locked": {"lastModified": 0}}}}' > flake.lock
        git add . && git commit -q -m start && git push -q -u origin main
    )
    git clone -q "$top/hub" "$top/b"
}
on() { # on <clone> <save arguments>
    local laptop=$1
    shift
    NIXOS_CONFIG="$top/$laptop" XDG_STATE_HOME="$top/state-$laptop" XDG_RUNTIME_DIR="$top/run-$laptop" \
        bash "$save" "$@" < /dev/null > /dev/null 2>&1
}
progress() { jq -r "$1" "$top/run-b/nixos-config/save.json"; }
fails() { if "$@"; then echo "FAILED: should have stopped: $*" >&2; exit 1; fi; }
is() { # is <what> <expected> <found>
    [ "$2" = "$3" ] || { echo "FAILED $1: expected '$2', found '$3'" >&2; exit 1; }
    echo "ok $1"
}

# An edit made on GitHub itself, here through the clone a.
github() { git -C "$top/a" pull -q && echo "$2" > "$top/a/$1" && git -C "$top/a" commit -qam "github $1" && git -C "$top/a" push -q; }

fresh
github f from-github
echo mine > "$top/b/g"
on b run --name b
is "an edit on GitHub is taken in" "from-github mine" "$(git -C "$top/hub" show main:f main:g | xargs)"

fresh
github f from-github
echo mine > "$top/b/f"
fails on b run --name b
is "a clash with GitHub stops" "failed fetch" "$(progress '.state + " " + .step')"
is "and leaves the edit" mine "$(cat "$top/b/f")"
is "and no commit" start "$(git -C "$top/b" log -1 --format=%s)"

fresh
echo two > "$top/b/f"
on b run --name two
github f from-github
on b back "$(git -C "$top/b" rev-parse HEAD^)"
is "going back also undoes an edit on GitHub" start "$(git -C "$top/hub" show main:f)"

# The save made offline must survive a failed save that GitHub already holds.
fresh
echo first > "$top/b/f"
git -C "$top/b" commit -qam first
github g same
echo same > "$top/b/g"
BUILD_FAILS=1 fails on b run --name "github g"
is "an unsent save is not undone" "first" "$(git -C "$top/b" log -1 --format=%s)"

fresh
echo mine > "$top/b/f"
BUILD_FAILS=1 fails on b run --name b
is "a failed build undoes the commit" "start mine" "$(git -C "$top/b" log -1 --format=%s) $(cat "$top/b/f")"

fresh
on b update
is "an update is sent" Update "$(git -C "$top/hub" log -1 --format=%s main)"
is "and is from today, however old nixpkgs is" 0 "$(NIXOS_CONFIG="$top/b" XDG_STATE_HOME="$top/state-b" XDG_RUNTIME_DIR="$top/run-b" bash "$save" status | jq .days)"
fresh
BUILD_FAILS=1 fails on b update
is "a failed update leaves nothing" "start " "$(git -C "$top/b" log -1 --format=%s) $(git -C "$top/b" status --porcelain)"

# The timer. Only an old update, and nothing unsaved, starts a new one.
last() { git -C "$top/hub" log -1 --format=%s main; }
fresh
on b auto
is "no update by itself within a week" start "$(last)"
GIT_AUTHOR_DATE='2020-01-01T00:00:00' fresh
echo mine > "$top/b/f"
on b auto
is "nor with something unsaved" "start mine" "$(last) $(cat "$top/b/f")"
git -C "$top/b" checkout -q f
mv "$top/hub" "$top/away"
on b auto
mv "$top/away" "$top/hub"
is "nor offline" "start" "$(last)"
BUILD_FAILS=1 fails on b auto
is "one that fails leaves nothing" "start " "$(git -C "$top/b" log -1 --format=%s) $(git -C "$top/b" status --porcelain)"
on b auto
is "and is not tried again that day" start "$(last)"
touch -d yesterday "$top/state-b/nixos-config/auto"
on b auto
is "but the next day" Update "$(last)"

# Files edited while a build runs, which then fails.
fresh
echo unsent > "$top/b/g" && git -C "$top/b" commit -qam unsent
BUILD_FAILS=1 BUILD_EDITS="$top/b/f" fails on b update
is "a failed update keeps an edit and an unsent save" "unsent edited unsent" "$(git -C "$top/b" log -1 --format=%s) $(cat "$top/b/f" "$top/b/g" | xargs)"
is "and has the old versions" "M f" "$(git -C "$top/b" status --porcelain | xargs)"
fresh
echo two > "$top/b/f" && git -C "$top/b" commit -qam two
BUILD_FAILS=1 BUILD_EDITS="$top/b/f" fails on b back "$(git -C "$top/b" rev-parse HEAD^)"
is "so does going back, in the same file" "failed two edited" "$(progress .state) $(git -C "$top/b" log -1 --format=%s) $(cat "$top/b/f")"

# The terminal is closed in the middle of a build.
fresh
echo mine > "$top/b/f"
BUILD_SLOW=1 on b run --name b &
for _ in $(seq 50); do [ "$(progress .step 2> /dev/null)" != build ] || break; sleep 0.1; done
pkill -HUP -f "$save run --name b"
wait $! || true
is "a closed window ends the save" "failed start mine" "$(progress .state) $(git -C "$top/b" log -1 --format=%s) $(cat "$top/b/f")"

# Made here, so that no key stands in this file.
fresh
printf 'a\nb\nkey = "ghp_%s"\n' "$(sha256sum <<< x | head -c 36)" > "$top/b/new"
fails on b run --name b
is "a token stays here" "secret new 3" "$(progress '"\(.state) \(.file) \(.line)"')"
is "and no commit holds it" "start ?? new" "$(git -C "$top/b" log -1 --format=%s) $(git -C "$top/b" status --porcelain)"
git -C "$top/b" add new && git -C "$top/b" commit -qm "by hand"
fails on b run --name b
is "nor is one sent that was committed by hand" "secret start by hand" \
    "$(progress .state) $(git -C "$top/hub" log -1 --format=%s main) $(git -C "$top/b" log -1 --format=%s)"
fails on b update
is "nor with an update" "secret start" "$(progress .state) $(git -C "$top/hub" log -1 --format=%s main)"

fresh
echo new > "$top/b/new"
echo changed > "$top/b/f"
on b try
on b discard
is "discard after try" "" "$(git -C "$top/b" status --porcelain)"
is "a discard can be found again" true "$(NIXOS_CONFIG="$top/b" XDG_STATE_HOME="$top/state-b" XDG_RUNTIME_DIR="$top/run-b" bash "$save" status | jq .aside)"
on b undiscard
is "undo a discard" "new changed" "$(cat "$top/b/new" "$top/b/f" | xargs)"
fresh
echo changed > "$top/b/f"
on b try
is "a try does not say saved" tried "$(progress .state)"
SWITCH_CODE=126 fails on b try
is "a try not approved" "Not running" "$(progress .title)"
SWITCH_CODE=126 fails on b run --name b
is "a save not approved" "Saved, not running" "$(progress .title)"
SWITCH_CODE=4 fails on b run --name b
is "a service that did not start" "Saved, with a problem" "$(progress .title)"
is "it counts as applied" "$(git -C "$top/b" rev-parse HEAD)" "$(cat "$top/state-b/nixos-config/applied")"
fresh
echo blank > "$top/b/f"
on b run --name "   "
is "a blank save name falls back to Save" Save "$(git -C "$top/hub" log -1 --format=%s main)"
echo "All passed."
