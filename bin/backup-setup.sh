#!/usr/bin/env bash
# One-time restic setup for the USB backup drive, started from Setup or Settings. The
# password goes to /etc/restic, never to this repo. After this, a daily timer
# backs up whenever the drive is plugged in.
set -euo pipefail

# The drive first: a password without a backup must not look like a finished setup.
if [ ! -e /dev/disk/by-label/backup ]; then
    echo "Plug in the backup drive, then do this again."
    echo
    echo "A new drive is prepared once. That erases it. Find its partition here:"
    echo
    lsblk -o NAME,SIZE,TYPE,MODEL,LABEL
    echo
    echo "Then type this in a terminal, with that name in place of sdX1:"
    echo "  sudo mkfs.ext4 -L backup /dev/sdX1"
    exit 1
fi

if [ ! -s /etc/restic/password ]; then
    echo "Write this password down somewhere other than this laptop (a password"
    echo "manager or paper). It is kept only in /etc/restic here, so if the laptop"
    echo "is lost, the backup drive cannot be opened without it."
    printf 'Choose a restic password: '
    read -rs first || exit 1
    printf '\nRepeat it: '
    read -rs second || exit 1
    printf '\n'
    [ "$first" = "$second" ] || {
        echo "Passwords do not match." >&2
        exit 1
    }
    [ -n "$first" ] || {
        echo "The password cannot be empty." >&2
        exit 1
    }
    sudo install -d -m 755 /etc/restic
    sudo install -m 600 /dev/null /etc/restic/password
    printf '%s\n' "$first" | sudo tee /etc/restic/password >/dev/null
fi

sudo systemctl start restic-backups-usb || {
    sudo systemctl status --no-pager restic-backups-usb
    exit 1
}

echo
echo "Backup finished."
echo "Restore everything with:"
echo "  sudo mount /dev/disk/by-label/backup /mnt/backup"
echo "  sudo restic -r /mnt/backup/restic restore latest --target /"
