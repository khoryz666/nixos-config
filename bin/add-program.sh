#!/usr/bin/env bash
# add-program: find a program and add it to the system, without opening a file.
#
# INTENT
# - The result is one plain line in modules/software.nix, the same line a person
#   would type. Nothing here is a second place where programs are listed.
# - It only edits. Installing happens at Win+S with everything else, so it shows
#   up in History.
# - Search is a local index of the nixpkgs version this repo is pinned to. What
#   it finds is what will be installed, and it answers offline and at once.
#
# The index takes a minute or two to build and is rebuilt when flake.lock moves.
# DEBUG: `add-program search blend | jq`, ~/.cache/nixos-config/packages-*.tsv
set -euo pipefail

repo="${NIXOS_CONFIG:-$HOME/nixos-config}"
list="$repo/modules/software.nix"
# New lines go above this comment. If it is ever removed, `add` says so.
marker='# Open > add puts new programs above this line'
cache="${XDG_CACHE_HOME:-$HOME/.cache}/nixos-config"
rev=$(jq -r '.nodes.nixpkgs.locked.rev' "$repo/flake.lock")
index="$cache/packages-$rev.tsv"

case "${1:-}" in
    index)
        [ ! -s "$index" ] || exit 0
        mkdir -p "$cache"
        exec 9> "$cache/lock"
        flock -n 9 || exit 0
        # legacyPackages.x86_64-linux.blender becomes blender.
        nix search --inputs-from "$repo" nixpkgs '^' --json 2>/dev/null \
            | jq -r 'to_entries[] | [(.key | split(".")[2:] | join(".")), (.value.description // "" | gsub("[\t\n]"; " "))] | @tsv' \
            > "$index.tmp"
        [ -s "$index.tmp" ] || { rm -f "$index.tmp"; echo "The search came back empty." >&2; exit 1; }
        find "$cache" -name 'packages-*.tsv' -delete
        mv "$index.tmp" "$index"
        ;;
    search)
        [ -s "$index" ] || { echo '{"ready": false, "found": []}'; exit 0; }
        q=${2:-}
        # Exact name, then names that start with it, then the rest. Shorter
        # names first, because the plain program beats its plugins.
        awk -F '\t' -v q="${q,,}" '
            BEGIN { if (q == "") exit }
            { name = tolower($1) }
            name == q { print 0 "\t" length(name) "\t" $0; next }
            index(name, q) == 1 { print 1 "\t" length(name) "\t" $0; next }
            index(name, q) { print 2 "\t" length(name) "\t" $0; next }
            length(q) > 3 && index(tolower($2), q) { print 3 "\t" length(name) "\t" $0 }' "$index" \
            | sort -t $'\t' -k1,1n -k2,2n | awk 'NR <= 8' | cut -f3- \
            | jq -R 'split("\t") | {name: .[0], about: (.[1] // "")}' | jq -s '{ready: true, found: .}'
        ;;
    add)
        name=${2:?program}
        # Letters, digits and dots only: this text goes into a Nix file.
        [[ "$name" =~ ^[A-Za-z0-9_][A-Za-z0-9_+-]*(\.[A-Za-z0-9_][A-Za-z0-9_+-]*)*$ ]] \
            || { echo "Not a program name: $name" >&2; exit 2; }
        grep -qF "$marker" "$list" || { echo "The line \"$marker\" is missing from modules/software.nix." >&2; exit 1; }
        entry=$name
        # Nix reads 0ad as a number followed by a word, so such names are quoted.
        [[ "$name" =~ ^[0-9] ]] && entry="pkgs.\"$name\""
        # Read whole first: under pipefail, grep -q stopping early can fail the pipe.
        # Scope to environment.systemPackages so option/attribute names elsewhere do not match.
        pkgs_block=$(sed -n '/environment\.systemPackages = with pkgs; \[/,/^  \];/p' "$list" | sed 's/#.*//' | tr -s ' \t[]();' '\n')
        if grep -qxF -- "$name" <<< "$pkgs_block" || grep -qxF -- "$entry" <<< "$pkgs_block"; then
            echo "$name is already in your system." >&2
            exit 0
        fi
        sed -i "s|^\( *\)$marker|\1$entry\n&|" "$list"
        # To stderr: Open reads stdout as JSON, and a terminal shows both.
        echo "Added $name. Press Win S to install it." >&2
        ;;
    *) echo "add-program search TEXT | add NAME | index" >&2; exit 2 ;;
esac
