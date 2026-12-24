#!/usr/bin/env bash
# Runs bin/factory-reset-boot.sh on a disk in a file. Needs root, btrfs-progs and
# loop devices: sudo bash tests/factory-reset.sh
set -euo pipefail

boot="$(cd "$(dirname "$0")/.." && pwd)/bin/factory-reset-boot.sh"
work=$(mktemp -d)
top="$work/top"
truncate -s 400M "$work/disk"
mkfs.btrfs -q "$work/disk"
disk=$(losetup --find --show "$work/disk")
trap 'umount "$top" 2> /dev/null || true; losetup -d "$disk"; rm -rf "$work"' EXIT
mkdir "$top"

open() { mount -t btrfs -o subvolid=5 "$disk" "$top"; }
start() { DISK="$disk" TOP="$top" NOW=100000 bash "$boot" > /dev/null; open; }
is() { # is <what> <expected> <found>
    [ "$2" = "$3" ] || { echo "FAILED $1: expected '$2', found '$3'" >&2; exit 1; }
    echo "ok $1"
}
# What a start leaves: the user's file, the system's file, and any leftovers.
left() { (cd "$top" && find home/me nix/system ./*.old nix/var/factory-reset 2> /dev/null | sort | xargs) || true; }
# A laptop with a file, a snapshot of it, and a request.
laptop() {
    local volume
    for volume in root home log nix; do btrfs -q subvolume create "$top/$volume"; done
    btrfs -q subvolume create "$top/home/.snapshots"
    echo mine > "$top/home/me"
    btrfs -q subvolume snapshot "$top/home" "$top/home/.snapshots/1"
    mkdir "$top/nix/var"
    echo system > "$top/nix/system"
    [ -z "$1" ] || echo "$1" > "$top/nix/var/factory-reset"
}
again() { umount "$top"; mkfs.btrfs -q -f "$disk"; open; laptop "$1"; }

open
laptop ""
umount "$top"; start
is "no request" "home/me nix/system" "$(left)"
for old in "wipe 90000" "wipe 110000" "wipe" "wipe soon"; do
    again "$old"
    umount "$top"; start
    is "dropped: $old" "home/me nix/system" "$(left)"
done
again "wipe 99990"
umount "$top"; start
is "a reset" "nix/system" "$(left)"
is "snapshots have a place again" yes "$([ -d "$top/home/.snapshots" ] && echo yes)"
# The power went out after home was moved aside. Finished however late it is.
again "wipe 1"
mv "$top/root" "$top/root.old"
mv "$top/home" "$top/home.old"
umount "$top"; start
is "a reset cut while moving" "nix/system" "$(left)"
# The power went out while deleting. What is new since then stays.
again "clean"
btrfs -q subvolume create "$top/home.old"
umount "$top"; start
is "a reset cut while deleting" "home/me nix/system" "$(left)"
echo "All passed."
