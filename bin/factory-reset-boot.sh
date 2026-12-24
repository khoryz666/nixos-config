#!/usr/bin/env bash
# The half of factory-reset that erases. Runs in the initrd on every start, after
# the disk is unlocked and before it is mounted (modules/reset.nix). Without a
# request it does nothing.
#
# INTENT
# - Each subvolume is moved aside and a new, empty one takes its name. That takes
#   a moment. Deleting the old ones comes after, so a power cut at any point
#   leaves a laptop that starts.
# - Two states. "wipe": swap them, then write "clean". "clean": only delete what
#   was moved aside. So a cut during deletion never erases the new files too.
# - A request older than an hour is dropped. Someone who picked an earlier system
#   in the boot menu must not lose everything weeks later.
# - /nix is never touched, and /boot is not even mounted here.
# - Only bash, coreutils, mount and btrfs exist this early.
#
# TEST: DISK=/dev/loop0 TOP=/tmp/top bash factory-reset-boot.sh
set -euo pipefail

disk=${DISK:-/dev/mapper/cryptroot}
top=${TOP:-/run/factory-reset}
now=${NOW:-$(date +%s)}
request="$top/nix/var/factory-reset"
volumes=(root home log)

mkdir -p "$top"
mount -t btrfs -o subvolid=5 "$disk" "$top"
trap 'umount "$top"' EXIT

[ -e "$request" ] || exit 0
read -r state asked < "$request" || true

say() {
    echo "$1"
    plymouth display-message --text="$1" 2> /dev/null || true
}

put() { # whole or not at all
    echo "$1" > "$request.new"
    sync "$request.new"
    mv "$request.new" "$request"
    btrfs filesystem sync "$top" > /dev/null
}

# Snapshots, and those Docker makes, are subvolumes inside others, and a
# subvolume that holds one cannot be deleted. The deepest go first.
erase() {
    local line
    while IFS= read -r line; do
        [ -z "$line" ] || erase "$top/${line#* path }"
    done <<< "$(btrfs subvolume list -o "$1")"
    btrfs subvolume delete "$1" > /dev/null
}

if [ "$state" = wipe ]; then
    # One already begun is always finished, however long the laptop was off.
    if [ ! -e "$top/root.old" ] && { ! [[ "${asked:-}" =~ ^[0-9]+$ ]] \
        || [ $((now - asked)) -gt 3600 ] || [ $((now - asked)) -lt -3600 ]; }; then
        echo "An old request for a factory reset was dropped. Nothing was erased."
        rm -f "$request"
        exit 0
    fi
    say "Factory reset. Keep the laptop on."
    for name in "${volumes[@]}"; do
        # Either half may be done already, if the power went out here.
        [ -e "$top/$name.old" ] || mv "$top/$name" "$top/$name.old"
        [ -e "$top/$name" ] || btrfs subvolume create "$top/$name" > /dev/null
    done
    for name in root home; do # where snapper keeps its snapshots, as in disk.nix
        [ -e "$top/$name/.snapshots" ] || btrfs subvolume create "$top/$name/.snapshots" > /dev/null
    done
    put clean
fi

for name in "${volumes[@]}"; do
    [ ! -e "$top/$name.old" ] || erase "$top/$name.old"
done
rm -f "$request"
btrfs filesystem sync "$top" > /dev/null
say "Factory reset done."
