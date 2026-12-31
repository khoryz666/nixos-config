#!/usr/bin/env bash
# bin/restore.sh with folders that stand in for the snapshots of /home. Restoring
# must never lose the file as it is now. Works in a folder of its own in $HOME,
# because only files under /home have copies.
set -euo pipefail

restore="$(cd "$(dirname "$0")/.." && pwd)/bin/restore.sh"
work=$(mktemp -d "$HOME/restore-test.XXXXXX")
trap 'rm -rf "$work"' EXIT
export SNAPSHOTS="$work/snapshots"
is() { # is <what> <expected> <found>
    [ "$2" = "$3" ] || { echo "FAILED $1: expected '$2', found '$3'" >&2; exit 1; }
    echo "ok $1"
}
# snapshot <number> <text> <date>: a copy of the file as it was then
snapshot() {
    local copy="$SNAPSHOTS/$1/snapshot/${file#/home/}"
    mkdir -p "${copy%/*}"
    echo "$2" > "$copy"
    touch -d "$3" "$copy"
}

file="$work/my notes.txt"
snapshot 1 first 2026-01-01
snapshot 2 first 2026-01-01
snapshot 3 second 2026-01-02
echo now > "$file"

is "each version once, newest first" "second first" "$(bash "$restore" list "$file" | jq -r '.[].copy' | xargs -d '\n' cat | xargs)"
bash "$restore" put "$SNAPSHOTS/1/snapshot/${file#/home/}" "$file"
is "the old version is back" first "$(cat "$file")"
is "the present one is kept beside it" now "$(cat "$work/my notes before restore "*.txt)"
if bash "$restore" put /etc/hostname "$file" 2> /dev/null; then echo "FAILED: took a file that is no copy" >&2; exit 1; fi
if bash "$restore" put "$SNAPSHOTS/1/snapshot/../../../../etc/hostname" "$file" 2> /dev/null; then echo "FAILED: allowed path traversal" >&2; exit 1; fi
is "a refused copy changes nothing" first "$(cat "$file")"
# Same-second restore must not overwrite the existing file.
echo latest > "$file"
bash "$restore" put "$SNAPSHOTS/1/snapshot/${file#/home/}" "$file"
bash "$restore" put "$SNAPSHOTS/3/snapshot/${file#/home/}" "$file"
is "same-second restores keep every copy" "3" "$(find "$work" -maxdepth 1 -name 'my notes before restore *.txt' | wc -l | tr -d ' ')"
rm "$file"
bash "$restore" put "$SNAPSHOTS/3/snapshot/${file#/home/}" "$file"
is "a deleted file comes back" second "$(cat "$file")"
# More than 12 distinct versions must cap cleanly without SIGPIPE under pipefail.
for n in $(seq 4 18); do
    snapshot "$n" "v$n" "2026-01-$(printf '%02d' "$n")"
done
is "more than 12 versions cap at 12" 12 "$(bash "$restore" list "$file" | jq 'length')"
echo "All passed."
