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
#
# Set by flake.nix: FLAKE is the address of this same commit, SOURCE its files.
set -euo pipefail

host=thinkpad
title() { gum style --bold --margin "1 0" "$1"; }

[ "$(id -u)" = 0 ] || exec sudo --preserve-env=FLAKE,SOURCE "$0" "$@"
[ -d /sys/firmware/efi ] || { echo "Start the installer in UEFI mode, not legacy BIOS." >&2; exit 1; }
# Retried: the first lookup on a network that has just come up can be slow.
curl -fsI -m 10 --retry 2 https://cache.nixos.org/nix-cache-info > /dev/null \
    || { echo "Connect to Wi-Fi first, from the top right corner." >&2; exit 1; }

title "Install on this ThinkPad"

# The installer's own USB stick is left out: its partitions are mounted.
mapfile -t disks < <(lsblk --json -b -o PATH,SIZE,MODEL,TYPE,MOUNTPOINTS | jq -r '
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
# disko asks for the passphrase itself, twice. The layout is the repo's own, with
# only the device replaced in a temporary copy.
layout=$(mktemp -d)
sed "s|device = \"/dev/[a-z0-9]*\";|device = \"$path\";|" "$SOURCE/hosts/$host/disk.nix" > "$layout/disk.nix"
grep -q "device = \"$path\";" "$layout/disk.nix" || { echo "disk.nix has no device line to replace." >&2; exit 1; }
# disko traces every step it takes, which buries its passphrase prompt. The
# trace goes to a log instead; the prompt is not traced, so it stays on screen.
exec 3> /tmp/install-disk.log
BASH_XTRACEFD=3 disko --mode destroy,format,mount --yes-wipe-all-disks "$layout/disk.nix" \
    || { echo "Formatting stopped. The steps are in /tmp/install-disk.log." >&2; exit 1; }
exec 3>&-

title "Installing. This takes a while."
nixos-install --flake "$FLAKE#$host" --no-root-passwd

title "Done. Remove the USB stick and restart."
echo "Log in as hongye with the password changeme. Setup does the rest."
gum confirm "Restart now?" && reboot
