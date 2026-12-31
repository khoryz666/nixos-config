#!/usr/bin/env bash
# settings: what each row in Settings (Win+X) opens, and the value beside it.
#
# INTENT
# - One name for each setting, used by the Settings panel, by Open (Win) and by
#   hand. The rows themselves are in noctalia/plugins/desk/lib/settings.luau.
#   A row there with no case here does nothing, so change both together.
# - Prefer the desktop's own keyboard-friendly panel. A terminal comes second.
# - `values` must be quick and must never fail. A missing tool gives an empty
#   value, not an empty Settings panel.
set -euo pipefail

repo="$HOME/nixos-config"
mode_file="${XDG_CONFIG_HOME:-$HOME/.config}/noctalia/mode.toml"

in_terminal() {
    setsid -f ghostty -e sh -c "$1; echo; printf 'Press Enter to close. '; read -r _" > /dev/null 2>&1
}
desk() { noctalia msg panel-open "hongye/desk:$1" ${2:+"$2"}; }

configured_mode() {
    if [ -f "$mode_file" ]; then
        sed -n 's/^mode = "\(.*\)"/\1/p' "$mode_file" | head -n1
    else
        echo auto
    fi
}

cycle_mode() {
    case "$(configured_mode)" in
        auto) day-night light ;;
        light) day-night dark ;;
        *) day-night auto ;;
    esac
}

values() {
    local wifi wired bluetooth phone sound scale battery power_mode focus night theme_cfg theme_now theme_label days fingers version file out
    # The slow questions go out together, each to its own file: one after
    # another they took seconds the first time (power profiles alone 4.7 s).
    out=$(mktemp -d)
    trap 'rm -rf "$out"' EXIT
    timeout 6 nmcli -t -f ACTIVE,SSID dev wifi list --rescan no 2>/dev/null | sed -n 's/^yes://p' | awk 'NR == 1' > "$out/wifi" &
    timeout 6 nmcli -t -f TYPE,STATE,CONNECTION dev 2>/dev/null | awk -F: '$1 == "ethernet" && $2 == "connected" { print $3 != "" ? $3 : "Ethernet"; exit }' > "$out/wired" &
    # "on" or "off". Without an adapter Noctalia prints an error here instead.
    timeout 6 noctalia msg bluetooth-status 2>/dev/null | grep -xE 'on|off' > "$out/bluetooth" &
    timeout 6 wpctl get-volume @DEFAULT_AUDIO_SINK@ 2>/dev/null \
        | awk '{ print /MUTED/ ? "Muted" : sprintf("%d%%", $2 * 100 + 0.5) }' > "$out/sound" &
    timeout 6 niri msg --json outputs 2>/dev/null | jq -r '[.[] | .logical.scale // empty | . * 100 | round | "\(.)%"] | join(", ")' > "$out/scale" &
    timeout 6 powerprofilesctl get 2>/dev/null | sed 's/power-saver/Power saver/; s/balanced/Balanced/; s/performance/Performance/' > "$out/mode" &
    timeout 6 fprintd-list "$USER" 2>/dev/null | grep -c ' - #' > "$out/fingers" &
    timeout 6 phone list 2>/dev/null | jq -r '.phones[0] // empty | .name + (if .charge then ", \(.charge)%" else "" end)' > "$out/phone" &
    timeout 6 noctalia msg notification-dnd-status 2>/dev/null | tr -d "'[:space:]" > "$out/focus" &
    timeout 6 noctalia msg config-get nightlight.enabled 2>/dev/null | tr -d "'[:space:]" > "$out/night" &
    timeout 6 noctalia msg theme-mode-get 2>/dev/null | tr -d "'[:space:]" > "$out/theme_now" &
    wait
    wifi=$(cat "$out/wifi"); wired=$(cat "$out/wired"); bluetooth=$(cat "$out/bluetooth"); sound=$(cat "$out/sound")
    [ -n "$wifi" ] || wifi="$wired"
    phone=$(cat "$out/phone"); scale=$(cat "$out/scale"); power_mode=$(cat "$out/mode"); fingers=$(cat "$out/fingers")
    focus=$(cat "$out/focus"); night=$(cat "$out/night"); theme_now=$(cat "$out/theme_now")
    rm -rf "$out"
    trap - EXIT
    case "$focus" in
        on) focus="On" ;;
        off) focus="Off" ;;
        *) focus="" ;;
    esac
    case "$night" in
        true) night="On" ;;
        false) night="Off" ;;
        *) night="" ;;
    esac
    theme_cfg=$(configured_mode)
    case "$theme_cfg" in
        light) theme_label="Light" ;;
        dark) theme_label="Dark" ;;
        *) theme_label="Auto${theme_now:+, $theme_now}" ;;
    esac
    battery=""
    for file in /sys/class/power_supply/BAT*/capacity; do
        if [ -r "$file" ]; then battery="$(cat "$file")%"; fi
    done
    days=$(git -C "$repo" log -1 --format=%at -- flake.lock 2>/dev/null || true)
    days=$(( ($(date +%s) - ${days:-$(date +%s)}) / 86400 )) # as in save.sh
    version=$(nixos-version 2>/dev/null | cut -d. -f1,2 || true)
    jq -n --arg wifi "${wifi:-Not connected}" --arg bluetooth "$bluetooth" --arg phone "$phone" --arg sound "$sound" --arg displays "$scale" \
        --arg focus "$focus" --arg night "$night" --arg mode "$theme_label" \
        --arg battery "$power_mode${battery:+${power_mode:+, }$battery}" --arg days "$days" \
        --arg fingers "${fingers:-0}" --arg version "$version" '
        def cap: (.[0:1] | ascii_upcase) + .[1:];
        {wifi: $wifi, bluetooth: ($bluetooth | cap), phone: $phone, sound: $sound, displays: $displays,
         focus: $focus, night: $night, mode: $mode, battery: $battery,
         updates: (if $days == "0" then "Today" elif $days == "1" then "Yesterday" else "\($days) days ago" end),
         fingerprint: (if $fingers == "0" then "None" elif $fingers == "1" then "1 finger" else "\($fingers) fingers" end),
         about: ("NixOS " + $version)}'
}

case "${1:-}" in
    "") desk settings ;;
    values) values ;;
    wifi) noctalia msg panel-open control-center network ;;
    bluetooth) noctalia msg panel-open control-center bluetooth ;;
    printers) setsid -f system-config-printer > /dev/null 2>&1 ;;
    disks) noctalia msg panel-open rylos/usb-manager:panel ;;
    displays) noctalia msg panel-open raycursive/niri-displays:panel ;;
    focus)
        noctalia msg notification-dnd-toggle
        noctalia msg plugin hongye/desk:service all focus > /dev/null 2>&1 || true
        ;;
    night) noctalia msg nightlight-toggle ;;
    sound) noctalia msg panel-open control-center audio ;;
    battery) noctalia msg panel-open control-center power ;;
    mode) cycle_mode ;;
    mode-light) day-night light ;;
    mode-dark) day-night dark ;;
    mode-auto) day-night auto ;;
    look) noctalia msg settings-open ;;
    backups) desk backups ;;
    restore) desk backups restore ;;
    password) in_terminal "setup password" ;;
    fingerprint) in_terminal "setup fingerprint" ;;
    updates) desk updates ;;
    history) desk history ;;
    files) setsid -f ghostty --working-directory="$repo" -e hx . > /dev/null 2>&1 ;;
    # file and line are given by a failed save, so Enter lands on the mistake.
    edit) setsid -f ghostty --working-directory="$repo" -e hx -- "${2:?file}:${3:-1}" > /dev/null 2>&1 ;;
    diff) setsid -f ghostty -e save show "${2:?save}" > /dev/null 2>&1 ;;
    log) setsid -f ghostty -e save log > /dev/null 2>&1 ;;
    backup) in_terminal "backup-setup" ;;
    phone) in_terminal "phone pair" ;;
    phone-send) in_terminal "phone send" ;;
    phone-setup) in_terminal "phone setup" ;;
    phone-backup) in_terminal "backup-setup phone" ;;
    phone-move) in_terminal "phone move" ;;
    keys) desk keys ;;
    setup) setup open ;;
    reset) factory-reset < /dev/null ;;
    about) in_terminal "nixos-version; uname -r; cat /sys/class/dmi/id/product_version 2>/dev/null || true" ;;
    *) echo "settings: no such setting: $1" >&2; exit 2 ;;
esac
