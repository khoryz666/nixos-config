#!/usr/bin/env bash
# install: `nix run github:khoryz666/nixos-config` from the NixOS installer USB.
#
# INTENT
# - One command and one form, in place of two long commands to copy.
# - Erasing a disk is the only step in this repo that cannot be undone. The disk
#   is named in full, and its name must be typed to go on.
# - Installs the exact commit this script came from, so the laptop, the repo copy
#   it makes and GitHub all agree.
# - The disk path matters only while formatting. After that everything is found
#   by partition label, so the repo needs no edit for a /dev/sda laptop.
# - A dropped download must not cost the whole install. It tries again by itself,
#   and running this again carries on with the disk already prepared. What was
#   downloaded or built stays on that disk.
#
# Another laptop than a ThinkPad: add `-- <name>` to the command, for hosts/<name>.
#
# Set by flake.nix: FLAKE is the address of this same commit, SOURCE its files,
# LOGIN the user name.
set -euo pipefail

host=${1:-thinkpad}
title() { gum style --bold --margin "1 0" "$1"; }

[ "$(id -u)" = 0 ] || exec sudo --preserve-env=FLAKE,SOURCE "$0" "$@"
[ -e "$SOURCE/hosts/$host/disk.nix" ] || { echo "There is no hosts/$host here. Look in hosts/ for the names." >&2; exit 1; }
[ -d /sys/firmware/efi ] || { echo "Start the installer in UEFI mode, not legacy BIOS." >&2; exit 1; }
# Retried: the first lookup on a network that has just come up can be slow.
curl -fsI -m 10 --retry 2 https://cache.nixos.org/nix-cache-info > /dev/null \
    || { echo "Connect to Wi-Fi first, from the top right corner." >&2; exit 1; }

title "Install $host on this laptop"

# True when an earlier run left our own layout mounted. Checked by the encrypted
# disk's name, so another system mounted at /mnt is never taken for ours.
prepared() {
    local dir
    for dir in /mnt /mnt/nix /mnt/home; do
        [[ "$(findmnt -n -o SOURCE --mountpoint "$dir")" == /dev/mapper/cryptroot* ]] || return 1
    done
    findmnt --mountpoint /mnt/boot > /dev/null
}

layout=""
swap=/mnt/nix/install-swap
cleanup() {
    [ -z "$layout" ] || rm -rf "$layout"
    swapoff "$swap" 2> /dev/null || true
    rm -f "$swap"
}
trap cleanup EXIT

prepare_disk() {
    # The installer's own USB stick is left out: its partitions are mounted.
    # --tree puts partitions inside their disk. Without it JSON is a flat list,
    # and a disk whose partitions are in use looks free to erase.
    mapfile -t disks < <(lsblk --json --tree -b -o PATH,SIZE,MODEL,TYPE,MOUNTPOINTS | jq -r '
        .blockdevices[] | select(.type == "disk" and .size > 20e9)
        | select([.. | .mountpoints? // empty | .[]? | select(. != null)] | length == 0)
        | "\(.path)   \(.size / 1e9 | round) GB   \(.model // "")"')
    [ "${#disks[@]}" -gt 0 ] || { echo "No disk found that can be erased." >&2; exit 1; }

    echo "Disk to erase"
    disk=$(gum choose "${disks[@]}")
    path=${disk%% *}

    echo
    echo "Everything on $disk will be gone. This cannot be undone."
    typed=$(gum input --prompt "Type ${path#/dev/} to erase it: ")
    [ "$typed" = "${path#/dev/}" ] || { echo "Stopped. Nothing was changed."; exit 1; }

    title "Choose a disk passphrase. You type it each time the laptop starts."
    # Asked here, in the same form as the rest: disko's own prompt comes after pages
    # of its output, which push this title off the screen.
    while :; do
        pass=$(gum input --password --prompt "Passphrase: ")
        again=$(gum input --password --prompt "Again: ")
        [ -z "$pass" ] || [ "$pass" != "$again" ] || break
        echo "They were empty or not the same. Try again."
    done

    # The layout is the repo's own, in a temporary copy with this disk and the
    # passphrase file filled in. The file is in memory and goes when this ends.
    layout=$(mktemp -d)
    printf '%s' "$pass" > "$layout/passphrase"
    sed -e "s|device = \"/dev/[a-z0-9]*\";|device = \"$path\";|" \
        -e "s|name = \"cryptroot\";|&\n            passwordFile = \"$layout/passphrase\";|" \
        "$SOURCE/hosts/$host/disk.nix" > "$layout/disk.nix"
    if ! grep -q "device = \"$path\";" "$layout/disk.nix" || ! grep -q passwordFile "$layout/disk.nix"; then
        echo "disk.nix has no device or cryptroot line to fill in. Nothing was changed." >&2
        exit 1
    fi

    echo "Erasing and formatting $path."
    disko --mode destroy,format,mount --yes-wipe-all-disks "$layout/disk.nix" > /tmp/install-disk.log 2>&1 \
        || { echo "Formatting stopped. The steps are in /tmp/install-disk.log." >&2; exit 1; }
}

if prepared; then
    echo "The disk is ready from the last try. Nothing will be erased."
    gum confirm "Carry on with the install?" \
        || { echo "Stopped. To start over, restart from the USB stick."; exit 1; }
else
    prepare_disk
fi

title "Installing. This takes a while."
# The USB system lives in memory and has no swap, so a heavy build can freeze the
# whole laptop. A swap file on the new, encrypted disk gives it room and goes when
# this ends. Two builds at a time, sharing the cores, keep the need small.
swapoff "$swap" 2> /dev/null || true
rm -f "$swap"
{ btrfs filesystem mkswapfile --size 16g "$swap" && swapon "$swap"; } > /dev/null \
    || echo "No swap file. The install goes on without it."
cores=$(( ($(nproc) + 1) / 2 ))
# --keep-going: one failed download does not cancel the rest, so each try gets
# further. Ctrl+C stops at once instead of counting as a failed try.
trap 'exit 130' INT
for try in 1 2 3 4 5; do
    nixos-install --flake "$FLAKE#$host" --no-root-passwd --keep-going \
        --max-jobs 2 --cores "$cores" && break
    if [ "$try" = 5 ]; then
        echo "The install did not finish. The error is above." >&2
        echo "Run the same command again to carry on. Nothing will be erased." >&2
        exit 1
    fi
    echo "Something failed. Trying again in 10 seconds, try $((try + 1)) of 5."
    sleep 10
done
trap - INT

title "Done. Remove the USB stick and restart."
echo "Log in as $LOGIN with the password changeme. Setup does the rest."
gum confirm "Restart now?" && reboot
