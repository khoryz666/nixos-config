#!/usr/bin/env bash
# One-time setup of a USB backup drive, started from Setup or Settings. After
# this, a backup starts whenever the drive is plugged in.
#   backup-setup         the laptop, on a drive named backup
#   backup-setup phone   an Android phone, on a drive named phone
#   backup-setup restore bring the laptop's files back, on a new or reset laptop
#
# INTENT
# - Bringing back never replaces a file that is there. A new laptop has links into
#   its own Nix store, and old ones in their place would break the desktop. What
#   Nix and GitHub bring themselves is left out for the same reason, see `leave`.
# - The password goes to /etc/restic, never to this repo.
# - It is tried on the drive before it is kept. A drive from before a factory
#   reset has its own password, and a wrong one here would stop every backup.
# - Doing this again repairs a wrong password.
set -euo pipefail

# The phone is only readable by the user, so its backup and password are the user's.
root="${BACKUP_ROOT:-}" # set only by tests/bring-back.sh
case "${1:-}" in
    "" | restore) name=backup; file=$root/etc/restic/password; unit=restic-backups-usb; owner=root ;;
    phone) name=phone; file=$root/etc/restic/phone-password; unit=restic-backups-phone; owner=$USER ;;
    *) echo "backup-setup [phone | restore]" >&2; exit 2 ;;
esac
drive=$root/dev/disk/by-label/$name
repo=$root/mnt/$name/restic
follow=""
cleanup() {
    [ -z "$follow" ] || kill "$follow" 2> /dev/null || true
    [ ! -e "$file.new" ] || sudo rm -f "$file.new" 2> /dev/null || true
}
trap cleanup EXIT

if [ "${1:-}" = restore ] && [ ! -e "$drive" ]; then
    printf 'Plug in the backup drive, then press Enter. '
    read -r _ || exit 1
    sleep 2 # the drive needs a moment to show its name
    [ -e "$drive" ] || { echo "There is no drive named backup."; exit 1; }
fi

# The drive first: a password without a backup must not look like a finished setup.
if [ ! -e "$drive" ]; then
    cat << TEXT
Plug in the $name drive. If you have used it for backups before, press Enter.

A new drive is prepared once, in Disks, which opens beside this window. This
erases the drive.

1. Choose the USB drive on the left. Check its name and size.
2. Under Volumes, open the menu with the gears and choose Format Partition.
3. Volume Name: $name. Type: Internal disk for use with Linux systems only (Ext4).
4. When it is done, come back here with Win Left.
TEXT
    setsid -f gnome-disks > /dev/null 2>&1 < /dev/null || true
    printf '\nPress Enter when the drive is ready. '
    read -r _ || exit 1
    [ -e "$drive" ] || { echo "There is no drive named $name yet. Do this again when there is."; exit 1; }
fi

sudo systemctl start "mnt-$name.mount"

# opens <password file>: 0 it opens the backup, 12 wrong password, else a fault.
opens() { sudo "$(command -v restic)" -r "$repo" --password-file "$1" --no-cache --no-lock cat config > /dev/null; }

store() {
    sudo install -d -m 755 "${file%/*}"
    sudo install -m 600 -o "$owner" /dev/null "$file.new"
    printf '%s\n' "$1" | sudo tee "$file.new" > /dev/null
}

# Left out when files are brought back, all in the home folder.
leave=(
    nixos-config             # comes from GitHub, and may be newer there
    .local/state/nixos-config # what this laptop has done, not the old one
    .local/state/noctalia    # locked with a key of the old laptop
    .local/state/nix .local/state/home-manager .nix-profile .nix-defexpr # links into the old Nix store
)

bring_back() {
    local key=$file list picked item skip=()
    sudo test -e "$repo/config" || { echo "This drive holds no backup."; exit 1; }
    [ "$(systemctl is-active "$unit" || true)" != activating ] \
        || { echo "A backup is running. Do this again when it is done."; exit 1; }
    if [ ! -s "$file" ] || ! opens "$file" 2> /dev/null; then
        printf 'Password of this drive: '
        read -rs picked || exit 1
        printf '\n'
        store "$picked"
        # Kept under this name until the end, so no daily backup starts in between.
        key=$file.new
        opens "$key" || { sudo rm -f "$key"; echo "That did not open the backups. Nothing was changed."; exit 1; }
    fi
    list=$(sudo "$(command -v restic)" -r "$repo" --password-file "$key" snapshots --json \
        | jq -r 'sort_by(.time) | reverse | .[:20][] | "\(.time[:10]) \(.time[11:16])  \(.hostname)\t\(.short_id)"')
    [ -n "$list" ] || { echo "This drive holds no backup."; exit 1; }
    picked=$(gum choose --header "Which copy? The newest is first." --label-delimiter $'\t' <<< "$list")
    [ -n "$picked" ] || exit 1
    echo "Files that are on this laptop already stay as they are."
    gum confirm "Bring the rest back?" || { [ "$key" = "$file" ] || sudo rm -f "$key"; echo "Nothing was changed."; exit 1; }
    for item in "${leave[@]}"; do skip+=(--exclude "$HOME/$item"); done
    sudo "$(command -v restic)" -r "$repo" --password-file "$key" restore "$picked" \
        --target "${root:-/}" --overwrite never "${skip[@]}" \
        || { [ "$key" = "$file" ] || sudo rm -f "$key"; echo "Some files did not come back. The reason is above."; exit 1; }
    [ "$key" = "$file" ] || sudo mv "$key" "$file" # backups go on with the same drive
    sudo nmcli connection reload || true
    sudo systemctl try-restart bluetooth || true
    sudo systemctl stop "mnt-$name.mount" || true
    printf '\nYour files are back. Log out and in once, so every app sees them.\n'
}
if [ "${1:-}" = restore ]; then
    bring_back
    exit
fi

# Draws how far restic is, from the lines the service writes to the journal. It
# moves every second: restic gives no percentage while it looks for changes, for
# the last files, or while it removes old backups, which can take the longest.
bar() {
    local line filled percent=0 what="Looking for changes" time
    SECONDS=0
    while :; do
        if read -r -t 1 line; then
            # [0:05] 12.34%  300 files 1.2 GiB, total 301 files 9.8 GiB, 0 errors ETA 1:00
            if [[ $line =~ ^\[[0-9:]+\]\ +([0-9]+)\.[0-9]+%.*,\ total\ .*\ ETA\ ([0-9:]+)$ ]]; then
                percent=${BASH_REMATCH[1]} what="Copying, ${BASH_REMATCH[2]} left"
            elif [[ $line =~ ^\[[0-9:]+\]\ +([0-9].*),\ total\ (.*),\ [0-9]+\ errors$ && ${BASH_REMATCH[1]} = "${BASH_REMATCH[2]}" ]]; then
                percent=100 what="Writing the last files"
            elif [[ $line =~ ^snapshot\ [0-9a-f]+\ saved$ ]]; then
                percent=100 what="Copied. Removing old backups"
            fi
        elif [ $? -le 128 ]; then # not a second without news, but the end
            break
        fi
        printf -v filled '%*s' $((percent * 30 / 100)) ''
        printf -v time '%d:%02d' $((SECONDS / 60)) $((SECONDS % 60))
        printf '\r\033[K[%-30s] %3d%%  %s  %s' "${filled// /#}" "$percent" "$time" "$what"
    done
    printf '\r\033[K'
}

# The phone's service tells how it ended by itself, see bin/phone.sh.
tell() { [ "$name" = phone ] || notify-send "$@" || true; }

note="The first time takes a while."
if sudo test -e "$repo/config"; then
    note="Only what is new or changed is copied."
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

if [ "$name" = phone ]; then
    sudo install -d -o "$owner" "$repo"
    echo "Plug in the phone, unlock it and choose File transfer on it."
fi
# It may have started by itself when the drive was plugged in.
if [ "$(systemctl is-active "$unit" || true)" != activating ]; then
    gum confirm "Back up now?" || {
        sudo systemctl stop "mnt-$name.mount" || true
        echo "Not now. It starts by itself the next time you plug the drive in."
        exit 0
    }
    since=now
else
    since=$(systemctl show --timestamp=unix -P InactiveExitTimestamp "$unit") # catch up with it
fi
echo "Backing up. $note"
sudo -v # if it has to ask again, then before the bar and not under it
exec {news}< <(exec journalctl -f -n all --since "$since" -o cat -u "$unit" 2> /dev/null)
follow=$!
bar <&"$news" &
drawing=$!
code=0
sudo systemctl start "$unit" || code=$?
kill "$follow" 2> /dev/null || true
wait "$drawing" || true # so it draws nothing over what comes next
[ "$code" = 0 ] || {
    tell -u critical "Laptop not backed up" "The window with the backup says why."
    sudo systemctl status --no-pager "$unit"
    exit 1
}

# The service ejects the drive when it ends. That takes a while if much is still to be written.
unplug="Eject the drive before you unplug it."
for _ in $(seq 60); do
    mountpoint -q "/mnt/$name" || { unplug="You can unplug the drive."; break; }
    sleep 1
done
printf '\nBackup finished. %s\n' "$unplug"
tell "Laptop backed up" "$unplug"
if [ "$name" = phone ]; then
    echo "Restore everything with:"
    echo "  sudo mount -m $drive /mnt/$name"
    echo "  restic -r $repo restore latest --target ~/Phone"
else
    echo "On a new laptop, Setup brings it back under Your files."
fi
