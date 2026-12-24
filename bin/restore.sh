#!/usr/bin/env bash
# restore: earlier copies of one file, from the hourly snapshots of /home.
#
# INTENT
# - Answer "give me this file from before" without knowing what a snapshot is.
# - Runs as the user. hosts/*/default.nix lets the user read the snapshots of
#   /home, so no root and no password is needed for one's own files.
# - Never overwrites. The file as it is now is kept beside the restored one.
# - Whole-system rollback is a different job: the boot menu does that.
#
# DEBUG: `restore list ~/Documents/a.txt | jq`, `ls /home/.snapshots`
set -euo pipefail

snapshots=/home/.snapshots

# A path under /home, as snapshots see it. The file itself may be gone.
inside() {
    local path=${1/#\~/$HOME}
    path=$(realpath -m -s -- "$path")
    case "$path" in
        /home/*) printf '%s' "${path#/home/}" ;;
        *) echo "Only files in your home folder have copies here." >&2; exit 1 ;;
    esac
}

case "${1:-}" in
    list)
        path=$(inside "${2:?file}")
        # Many snapshots hold the same version. One line for each distinct
        # version, newest first, dated by when the file was last written.
        for copy in "$snapshots"/*/snapshot/"$path"; do
            [ -f "$copy" ] || continue
            stat -c $'%Y\t%s\t%n' -- "$copy"
        done | sort -t $'\t' -k1,1nr -u | head -n 12 | jq -R '
            split("\t") as [$at, $size, $copy]
            | {copy: $copy, size: ($size | tonumber), at: ($at | tonumber),
               when: ($at | tonumber | strflocaltime("%Y-%m-%d %H:%M"))}' | jq -s .
        ;;
    put)
        copy=${2:?copy}
        path="/home/$(inside "${3:?file}")"
        [[ "$copy" == "$snapshots"/*/snapshot/* ]] || { echo "Not a snapshot: $copy" >&2; exit 1; }
        mkdir -p -- "$(dirname -- "$path")"
        if [ -e "$path" ]; then
            name=$(basename -- "$path")
            case "$name" in
                ?*.*) kept="${name%.*} before restore $(date +%H%M%S).${name##*.}" ;;
                *) kept="$name before restore $(date +%H%M%S)" ;;
            esac
            mv -n -- "$path" "$(dirname -- "$path")/$kept"
        fi
        cp -a -- "$copy" "$path"
        ;;
    folder)
        # For a whole folder, or a file whose name is forgotten: the newest copy
        # of that folder, or of the nearest one above it that has a copy.
        path=$(inside "${2:?folder}")
        numbers=$(find "$snapshots" -mindepth 1 -maxdepth 1 -printf '%f\n' | sort -rn)
        while [ "$path" != . ]; do
            for number in $numbers; do
                if [ -d "$snapshots/$number/snapshot/$path" ]; then
                    jq -n --arg folder "$snapshots/$number/snapshot/$path" '{folder: $folder}'
                    exit 0
                fi
            done
            path=$(dirname -- "$path")
        done
        echo "There are no copies yet." >&2
        exit 1
        ;;
    status)
        # Read by the Backups panel. The stamp is written by the backup service
        # in modules/software.nix, because the drive is usually unplugged.
        latest=$(find "$snapshots" -mindepth 1 -maxdepth 1 -printf '%T@\n' 2>/dev/null | sort -n | tail -n1 | cut -d. -f1 || true)
        usb=$(cat /var/lib/backup-usb/last 2>/dev/null || true)
        # A paired laptop gets nothing until Documents is shared with it. This
        # laptop is listed under the folder too, so sharing means two devices.
        paired=$(awk '
            /<folder / { documents = /path="[^"]*\/Documents\/?"/; devices = 0 }
            documents && /<device id="[^"]+"/ && ++devices > 1 { shared = 1 }
            /<\/folder>/ { documents = 0 }
            END { print shared ? "true" : "false" }' "$HOME/.config/syncthing/config.xml" 2>/dev/null || true)
        days=0
        [ -z "$usb" ] || days=$(( ($(date +%s) - $(date -d "$usb" +%s)) / 86400 ))
        jq -n --arg latest "${latest:-}" --arg usb "$usb" --argjson paired "${paired:-false}" \
            --argjson days "$days" '
            {snapshot: (if $latest == "" then "" else ($latest | tonumber | strflocaltime("%Y-%m-%d %H:%M")) end),
             usb: $usb, days: $days, paired: $paired}'
        ;;
    *) echo "restore list FILE | put COPY FILE | folder PATH | status" >&2; exit 2 ;;
esac
