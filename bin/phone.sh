#!/usr/bin/env bash
# phone: set up a Pixel, use it from the laptop, find an Android phone for its
# backup, or move files off it to make room.
#
# INTENT
# - Every day it is KDE Connect over Wi-Fi: list, ring, clip, send, files, pair. That
#   needs no USB debugging, which bank apps refuse. The phone's notices come in by
#   themselves. There is no panel for it: Open (Win) finds these by name, as it does
#   Bluetooth devices.
# - What a Pixel is set up with is in a repository of its own, android-config, as
#   this one is for the laptop. `phone setup` only gets the newest and starts it.
# - The rest is plain file transfer (MTP) over the cable. It needs no developer
#   settings, so it works on any Android phone. App data, texts and contacts are out of reach.
# - The backup itself is a restic service in modules/software.nix, like the
#   laptop's, set up by bin/backup-setup.sh. It calls `phone path` and `phone told`.
# - The two backup drives are never offered for moved files.
# - Move deletes from the phone, so each file is read again on both sides and
#   compared first. One that differs or fails stays on the phone. Each move has
#   its own folder, so two files with one name cannot replace each other.
#
# DEBUG: `ls $XDG_RUNTIME_DIR/gvfs` is the phone as folders. `phone list | jq` is what
# Open sees, and `kdeconnect-cli -l` what KDE Connect sees.
set -euo pipefail

# The backup service has the user's name but not the user's session.
export XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
export DBUS_SESSION_BUS_ADDRESS="${DBUS_SESSION_BUS_ADDRESS:-unix:path=$XDG_RUNTIME_DIR/bus}"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

stop() { echo "$1" >&2; exit 1; }

# Prints the folder the phone is mounted on. It holds one folder for each storage.
find_phone() {
    local uri root
    uri=$(gio mount -li | sed -n 's/.*activation_root=\(mtp:[^ ]*\).*/\1/p' | awk 'NR == 1')
    [ -n "$uri" ] || stop "No phone found. Plug it in, unlock it and choose File transfer on it."
    gio mount "$uri" > /dev/null 2>&1 || true # fails when it is mounted already
    root=$(find "$XDG_RUNTIME_DIR/gvfs" -mindepth 1 -maxdepth 1 -name 'mtp:host=*' -print -quit)
    [ -n "$root" ] && [ -n "$(ls -A "$root")" ] \
        || stop "The phone does not answer. Unlock it, plug it in again and choose File transfer."
    printf '%s' "$root"
}

# USB drives as "uuid <tab> device <tab> name", without the two backup drives.
drives() {
    lsblk -Jpo NAME,UUID,LABEL,SIZE,FSTYPE,TRAN | jq -r '
        .blockdevices[] | select(.tran == "usb") | recurse(.children[]?)
        | select(.uuid and .fstype and .fstype != "crypto_LUKS" and .label != "backup" and .label != "phone")
        | [.uuid, .name, "\(.label // "No name"), \(.size)"] | @tsv'
}

# choose_drive <question> <list>: prints the uuid.
choose_drive() {
    [ -n "$2" ] || stop "No drive found. Plug it in. If it is encrypted, unlock it in Settings, USB drives."
    awk -F '\t' '{ print $3 "\t" $1 }' <<< "$2" | gum choose --header "$1" --label-delimiter $'\t'
}

# open_drive <uuid> <list>: mounts it if needed. Sets device and folder.
open_drive() {
    device=$(awk -F '\t' -v uuid="$1" '$1 == uuid { print $2; exit }' <<< "$2")
    folder=$(lsblk -no MOUNTPOINT "$device" | head -n1)
    if [ -z "$folder" ]; then
        udisksctl mount -b "$device" > /dev/null
        folder=$(lsblk -no MOUNTPOINT "$device" | head -n1)
    fi
    [ -n "$folder" ] && [ -w "$folder" ] || stop "The drive cannot be written to."
}

close_drive() {
    sync -f "$folder"
    if udisksctl unmount -b "$device" > /dev/null 2>&1; then
        echo "You can unplug the drive."
    else
        echo "The drive is still in use. Eject it before you unplug it."
    fi
}

# tally <separator>: passes a list on, and shows how long it is so far. A phone is slow to list.
tally() {
    gawk -v RS="$1" -v ORS="$1" '
        NR % 25 == 1 { printf "\r\033[K%d so far", NR > "/dev/stderr" }
        { print }
        END { printf "\r\033[K" > "/dev/stderr" }'
}

# FAT and exFAT keep times to two seconds.
copy() { rsync -rt --modify-window=2 "$@"; }

# bar <done> <all>
bar() {
    local filled
    printf -v filled '%*s' $(($1 * 30 / $2)) ''
    printf '\r\033[K[%-30s] %d of %d' "${filled// /#}" "$1" "$2"
}

# stop, for work long enough that the window may be out of sight.
failed() { notify-send -u critical "Phone files not moved" "$1" || true; stop "$1"; }

# For the backup service, which starts when its drive is plugged in. The phone may
# come later or still be locked, so it gets ten minutes.
path() {
    local root try
    for try in $(seq "${PHONE_TRIES:-120}"); do
        if root=$(find_phone 2> /dev/null); then
            printf '%s\n' "$root"
            return
        fi
        [ "$try" != 1 ] || notify-send "Phone backup is waiting" "Plug in the phone, unlock it and choose File transfer." || true
        sleep 5
    done
    stop "No phone in ten minutes."
}

# The service ends with this. systemd sets SERVICE_RESULT.
told() {
    if [ "${SERVICE_RESULT:-}" = success ]; then
        notify-send "Phone backed up" "You can unplug the phone now, and the drive in a minute."
    else
        notify-send -u critical "Phone not backed up" "Unlock it, choose File transfer, then plug the drive in again."
    fi
}

move() {
    local root list uuid picked count size to files i f left=""
    root=$(find_phone)
    list=$(drives)
    uuid=$(choose_drive "Move files to which drive?" "$list")
    open_drive "$uuid" "$list"

    # Reading a whole phone takes many minutes, so the folders are chosen first.
    # Chat apps bury theirs in Android/media. The first folder of each path is the
    # storage, which only matters with an SD card.
    echo "Looking for folders."
    {
        find "$root" -mindepth 2 -maxdepth 3 \( -name '.*' -o -path "$root/*/Android" \) -prune -o -type d -printf '%P\n'
        find "$root"/*/Android/media -mindepth 4 -maxdepth 4 -type d -path '*/Media/*' ! -name '.*' -printf '%H/%P\n' 2> /dev/null \
            | awk -v root="$root/" '{ print substr($0, length(root) + 1) }' || true # no chat apps
    } | tally '\n' | sort > "$work/folders"
    [ -s "$work/folders" ] || stop "No folders found. Unlock the phone and try again."
    picked=$(awk '{ name = $0; sub(/^[^\/]*\//, "", name); print name "\t" $0 }' "$work/folders" \
        | gum choose --no-limit --height 20 --header "Space marks a folder, Enter goes on" --label-delimiter $'\t')
    [ -n "$picked" ] || stop "Nothing was chosen."

    echo "Counting."
    while IFS= read -r from; do
        find "$root/$from" -name '.*' -prune -o -type f -printf "%s\t%H/%P\0" || stop "The phone stopped answering. Nothing was moved."
    done <<< "$picked" | tally '\0' | sort -zu > "$work/files" # a folder and one inside it can both be marked
    gawk -v RS='\0' -v ORS='\0' -v root="$root/" -v total="$work/total" '{
            size += substr($0, 1, index($0, "\t") - 1); count++
            print substr($0, index($0, "\t") + 1 + length(root))
        } END { printf "%d %d\n", count, size > total }' "$work/files" > "$work/move"
    read -r count size < "$work/total"
    [ "$count" -gt 0 ] || stop "There are no files in there."
    [ "$size" -lt "$(df -B1 --output=avail "$folder" | tail -n1)" ] || stop "The drive has too little room. Nothing was moved."
    gum confirm --default=false "Move $count files, $(numfmt --to=si "$size"), and delete them from the phone?" || stop "Nothing was moved."

    to="$folder/Phone files/$(date '+%Y-%m-%d %H%M%S')"
    mkdir -p "$to"
    echo "Copying. Keep the phone unlocked."
    copy --info=progress2 --from0 --files-from="$work/move" "$root/" "$to/" \
        || { close_drive; failed "Copying stopped. Nothing was deleted from the phone."; }
    sync -f "$folder"
    echo "Checking each file, then deleting it from the phone."
    # A few at a time: rsync says nothing while it compares, which takes as long as copying.
    # Drop page cache on destination files so --checksum verifies bytes read back from the drive.
    mapfile -d '' -t files < "$work/move"
    for f in "${files[@]}"; do
        [ -f "$to/$f" ] && dd if="$to/$f" iflag=nocache count=0 status=none 2>/dev/null || true
    done
    for ((i = 0; i < count; i += 10)); do
        bar "$i" "$count"
        printf '%s\0' "${files[@]:i:10}" \
            | copy --checksum --remove-source-files --from0 --files-from=- "$root/" "$to/" || left=1
    done
    bar "$count" "$count"
    echo
    close_drive
    [ -z "$left" ] || failed "Some files are still on the phone. The reason is above."
    echo "$count files are now in ${to#"$folder/"} on the drive."
    notify-send "Phone files moved" "$count files are on the drive now." || true
}

# Kept in ~/Documents, because its lists are there to be edited. It is brought up to
# date first. Edits stay: if they clash with GitHub, or offline, it is used as it is.
setup() {
    local config="$HOME/Documents/android-config" github=khoryz666/android-config
    if [ ! -e "$config" ]; then
        git clone "https://github.com/$github.git" "$config" || stop "Could not fetch the phone setup. Connect to the internet and try again."
        git -C "$config" remote set-url --push origin "git@github.com:$github.git"
    else
        git -C "$config" pull -q --ff-only || echo "Could not get the newest lists from GitHub. Using the ones on this laptop."
    fi
    "$config/phone.sh" apply
}

# ------------------------------------------------- over Wi-Fi, with KDE Connect

kde() { timeout 15 kdeconnect-cli "$@"; }
# about <id> <interface> <property>: "82" or "true". Nothing if it cannot be read.
about() {
    timeout 3 busctl --user get-property org.kde.kdeconnect "/modules/kdeconnect/devices/$1${2:+/$2}" \
        "org.kde.kdeconnect.device${2:+.$2}" "$3" 2> /dev/null | cut -d' ' -f2- | tr -d '"' || true
}

# Paired and in reach. "id name" on each line.
near() { kde --list-available --id-name-only 2> /dev/null || true; }

list() {
    local id name charge
    near | while read -r id name; do
        charge=$(about "$id" battery charge)
        [[ "$charge" =~ ^[0-9]+$ ]] || charge=null # -1 until the phone has told
        jq -n --arg id "$id" --arg name "$name" --argjson charge "$charge" '{id: $id, name: $name, charge: $charge}'
    done | jq -s '{phones: .}'
}

# shortcut: with two phones in reach it takes the first. Ask which when that happens.
the_phone() {
    local id
    read -r id _ <<< "$(near)"
    [ -n "$id" ] || stop "The phone is not in reach. Put both on one Wi-Fi and open KDE Connect on it."
    printf '%s' "$id"
}

# send [file...]: without one, pick from the newest of the usual folders.
send() {
    local id picked
    id=$(the_phone)
    if [ $# = 0 ]; then
        picked=$(cd "$HOME" && find Downloads Documents Pictures -name '.*' -prune -o -type f -printf '%T@\t%p\n' 2> /dev/null \
            | sort -rn | awk 'NR <= 2000' | cut -f2- \
            | gum filter --no-limit --height 20 --placeholder "Type a part of the name. Tab marks more than one.") || true
        [ -n "$picked" ] || stop "Nothing was chosen."
        mapfile -t picked <<< "$picked"
        set -- "${picked[@]/#/$HOME/}"
    fi
    kde --device "$id" --share "$@"
}

files() {
    local id folder
    id=$(the_phone)
    kde --device "$id" --mount > /dev/null
    folder=$(kde --device "$id" --get-mount-point)
    mountpoint -q "$folder" || stop "The phone did not open its files. In KDE Connect on it, allow file access."
    setsid -f luciole "$folder" > /dev/null 2>&1
}

pair() {
    local id name list rows=()
    list=$(near)
    if [ -n "$list" ]; then
        read -r id name <<< "$list"
        id=$(about "$id" battery charge)
        [[ "$id" =~ ^[0-9]+$ ]] || id=""
        echo "$name is connected.${id:+ Battery $id%.}"
        gum confirm --default=false "Pair another phone?" || return 0
    fi
    echo "Open KDE Connect on the phone. Both must be on the same Wi-Fi."
    echo "Looking for it."
    kde --refresh || true
    while read -r id name; do
        [ -n "$id" ] || continue
        [ "$(about "$id" "" isReachable)" = true ] && [ "$(about "$id" "" isPaired)" = false ] && rows+=("$name"$'\t'"$id")
    done < <(sleep 5; kde --list-devices --id-name-only 2> /dev/null)
    [ "${#rows[@]}" -gt 0 ] || stop "No phone found. University and guest Wi-Fi often keep devices apart. The phone's own hotspot works."
    id=$(printf '%s\n' "${rows[@]}" | gum choose --header "Which phone?" --label-delimiter $'\t')
    [ -n "$id" ] || return 1
    kde --device "$id" --pair > /dev/null 2>&1
    echo "Accept on the phone, if it shows this key: $(about "$id" "" verificationKey)"
    for _ in $(seq 30); do
        if [ "$(about "$id" "" isPaired)" = true ]; then
            echo "Paired. Press Win and type phone to use it."
            return
        fi
        sleep 1
    done
    stop "It was not accepted. Do this again."
}

case "${1:-}" in
    list) list ;;
    ring) id=$(the_phone); kde --device "$id" --ring ;;
    clip) id=$(the_phone); kde --device "$id" --send-clipboard ;;
    send) shift; send "$@" ;;
    files) files ;;
    pair) pair ;;
    setup) setup ;;
    path) path ;;
    told) told ;;
    move) move ;;
    *) echo "phone list | ring | clip | send [FILE] | files | pair | setup | move | path | told" >&2; exit 2 ;;
esac
