#!/usr/bin/env bash
# Runs bin/save.sh in throwaway repositories, with stand-ins for Nix and root.
# Two laptops share one "GitHub". Run it by hand: bash tests/save.sh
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
stub nix '[ -z "${BUILD_FAILS:-}" ] || { echo "error: broken" >&2; exit 1; }; echo /nix/store/built'
stub system-switch 'exit "${SWITCH_CODE:-0}"'
stub pkexec 'exec "$@"'
stub checkout 'exit 0'
}
export PATH="$top/bin:$PATH"

# fresh: laptops a and b, both at the same save. Files f and g hold one line.
fresh() {
    rm -rf "$top"/{hub,a,b,state-*,run-*}
    git init -q --bare -b main "$top/hub"
    git clone -q "$top/hub" "$top/a" 2> /dev/null
    (
        cd "$top/a"
        git switch -q -c main 2> /dev/null || true
        echo start | tee f > g
        echo '{"nodes": {"nixpkgs": {"locked": {"lastModified": 0}}}}' > flake.lock
        git add . && git commit -q -m start && git push -q -u origin main
    )
    git clone -q "$top/hub" "$top/b"
}
on() { # on <laptop> <save arguments>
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

# Both laptops change f and g.
clash() {
    fresh
    echo from-a | tee "$top/a/f" > "$top/a/g"
    on a run --name a
    echo from-b | tee "$top/b/f" > "$top/b/g"
    fails on b run --name b
}
clash
is "a conflict names every file" "conflict f g" "$(progress '[.state, .files[]] | join(" ")')"
is "a conflict leaves the edits" from-b "$(cat "$top/b/g")"
on b run --name b --prefer other
is "the other side is taken" from-a "$(cat "$top/b/f")"
is "this side is kept aside" from-b "$(git -C "$top/b" show "$(git -C "$top/b" for-each-ref --format='%(refname)' refs/kept):f")"
clash
on b run --name b --prefer mine
is "this side is taken" from-b "$(git -C "$top/hub" show main:g)"
clash
BUILD_FAILS=1 fails on b run --name b --prefer other
is "a failed build does not undo the other laptop's save" a "$(git -C "$top/b" log -1 --format=%s)"

# One laptop deletes the file, the other edits it.
for side in mine other; do
    fresh
    rm "$top/a/f"
    on a run --name a
    echo from-b > "$top/b/f"
    fails on b run --name b
    is "deleted there, changed here" "0 1" "$(progress '"\(.other | length) \(.mine | length)"')"
    on b run --name b --prefer "$side"
    is "a deleted file, prefer $side" "$([ "$side" = mine ] && echo there || echo gone)" \
        "$([ -e "$top/b/f" ] && echo there || echo gone)"
done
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
echo "All passed."
