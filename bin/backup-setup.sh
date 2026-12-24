#!/usr/bin/env bash
# One-time setup of the USB backup drive, started from Setup or Settings. After
# this, a daily timer backs up whenever the drive is plugged in.
#
# INTENT
# - The password goes to /etc/restic, never to this repo.
# - It is tried on the drive before it is kept. A drive from before a factory
#   reset has its own password, and a wrong one here would stop every backup.
# - Doing this again repairs a wrong password.
set -euo pipefail

drive=/dev/disk/by-label/backup
repo=/mnt/backup/restic
file=/etc/restic/password

# The drive first: a password without a backup must not look like a finished setup.
if [ ! -e "$drive" ]; then
    cat << 'TEXT'
Plug in the backup drive. If you have used it for backups before, press Enter.

A new drive is prepared once, in Disks, which opens beside this window. This
erases the drive.

1. Choose the USB drive on the left. Check its name and size.
2. Under Volumes, open the menu with the gears and choose Format Partition.
3. Volume Name: backup. Type: Internal disk for use with Linux systems only (Ext4).
4. When it is done, come back here with Win Left.
TEXT
    setsid -f gnome-disks > /dev/null 2>&1 < /dev/null || true
    printf '\nPress Enter when the drive is ready. '
    read -r _ || exit 1
    [ -e "$drive" ] || { echo "There is no drive named backup yet. Do this again when there is."; exit 1; }
fi

# opens <password file>: 0 it opens the backup, 12 wrong password, else a fault.
opens() { sudo "$(command -v restic)" -r "$repo" --password-file "$1" --no-cache --no-lock cat config > /dev/null; }

store() {
    sudo install -d -m 755 /etc/restic
    sudo install -m 600 /dev/null "$file.new"
    printf '%s\n' "$1" | sudo tee "$file.new" > /dev/null
}

if sudo test -e "$repo/config"; then
    code=0
    [ ! -s "$file" ] || opens "$file" || code=$?
    if [ ! -s "$file" ] || [ "$code" = 12 ]; then
        echo "This drive already holds backups. Type the password it was made with."
        echo "If it is lost, rename the folder restic on the drive, and do this again."
        printf 'Password of this drive: '
        read -rs first || exit 1
        printf '\n'
        store "$first"
        opens "$file.new" || { sudo rm -f "$file.new"; echo "That did not open the backups. Nothing was changed."; exit 1; }
        sudo mv "$file.new" "$file"
    elif [ "$code" != 0 ]; then
        echo "The drive could not be read. The reason is above."
        exit 1
    fi
elif [ ! -s "$file" ]; then
    echo "Write this password down somewhere other than this laptop (a password"
    echo "manager or paper). If the laptop is lost, the backups cannot be opened"
    echo "without it."
    printf 'Choose a backup password: '
    read -rs first || exit 1
    printf '\nRepeat it: '
    read -rs second || exit 1
    printf '\n'
    [ "$first" = "$second" ] || { echo "Passwords do not match." >&2; exit 1; }
    [ -n "$first" ] || { echo "The password cannot be empty." >&2; exit 1; }
    store "$first"
    sudo mv "$file.new" "$file"
fi

echo "Backing up. The first time takes a while."
sudo systemctl start restic-backups-usb || {
    sudo systemctl status --no-pager restic-backups-usb
    exit 1
}

echo
echo "Backup finished."
echo "Restore everything with:"
echo "  sudo mount /dev/disk/by-label/backup /mnt/backup"
echo "  sudo restic -r /mnt/backup/restic restore latest --target /"
