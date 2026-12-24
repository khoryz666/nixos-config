#!/usr/bin/env bash
# factory-reset: put this laptop back to how it was right after the install.
#
# INTENT
# - No USB stick and no download. The system itself is in /nix, which is kept.
#   Everything a person or a program added is outside it, and is erased.
# - This half only asks and leaves a request. The erasing is done at the next
#   start by bin/factory-reset-boot.sh, before anything is in use.
# - What is lost is said in full first, with the changes that were never saved
#   and the age of the last backup. A word must be typed to go on.
# - The disk passphrase stays. A laptop that goes to someone else needs the USB
#   installer, which sets a new one.
#
# DEBUG: `sudo rm /nix/var/factory-reset` takes a request back.
# `journalctl -b -u factory-reset` shows what the start did.
set -euo pipefail

request=/nix/var/factory-reset
bold() { printf '\n\033[1m%s\033[0m\n\n' "$1"; }

if [ ! -t 0 ] || [ ! -t 1 ]; then
    setsid -f wezterm start --always-new-process -- factory-reset > /dev/null 2>&1 < /dev/null
    exit 0
fi

# A system that was only tried, or not yet restarted, has no reset in its start.
if [ ! -e /run/booted-system/etc/factory-reset ]; then
    echo "Save with Win S and restart once first. Then factory reset is ready."
    read -r _ || true
    exit 1
fi

clear
bold "Factory reset"
cat << 'TEXT'
Erased   Your files, apps' sign-ins, Wi-Fi, fingerprints, Docker, Steam games,
         and every local snapshot and earlier copy of a file.
Kept     The system and its programs, the disk passphrase, the USB backup drive
         and everything on GitHub.

Afterwards you log in with the password changeme, and Setup opens.
This cannot be undone.
TEXT
echo

unsaved=$(save status 2> /dev/null | jq -r 'if .linked then (.count // 0) + (.ahead // 0) else "unknown" end' || echo unknown)
case "$unsaved" in
    0) echo "System changes: all saved to GitHub." ;;
    unknown) echo "System changes: this laptop is not linked to GitHub, so any are lost." ;;
    *) echo "System changes: $unsaved not on GitHub. They will be lost. Win S saves them." ;;
esac
last=$(cat /var/lib/backup-usb/last 2> /dev/null || true)
echo "Last USB backup: ${last:-never}."
echo

typed=$(gum input --placeholder "" --prompt "Type erase to go on, or press Esc: ") || typed=""
if [ "$typed" != erase ]; then
    echo "Stopped. Nothing was changed. Press Enter to close."
    read -r _ || true
    exit 0
fi

# The time makes an old request harmless: see the other half.
printf 'wipe %s\n' "$(date +%s)" | sudo tee "$request" > /dev/null || { echo "Stopped. Nothing was changed."; exit 1; }
sync
echo "Restarting. Type the disk passphrase as usual. The first start takes a little longer."
sleep 3
systemctl reboot || {
    sudo rm -f "$request"
    echo "Could not restart, so the reset was taken back. Nothing was changed." >&2
    exit 1
}
