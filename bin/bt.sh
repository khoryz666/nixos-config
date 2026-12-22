#!/usr/bin/env bash
# bt: Bluetooth for the Win+B panel and for Open.
#
# INTENT
# - Noctalia's plugin API has no Bluetooth, so this is the bridge: bluetoothctl
#   in, JSON out. Swap it for the API if one appears, and the panel stays.
# - Every wait has an end. A device that is off must read as "did not answer",
#   never as a panel that hangs.
# - Pairing is the one step with a conversation, so it streams one JSON object a
#   line and takes the answer through a pipe (`bt answer yes`).
#
# DEBUG: `bt list | jq`, `bt pair AA:BB:CC:DD:EE:FF`
set -euo pipefail

answers="${XDG_RUNTIME_DIR:-/tmp}/nixos-config/bt-answer"

# Read whole first: under pipefail, grep -q stopping early can fail the pipe.
powered() { grep -q 'Powered: yes' <<< "$(bluetoothctl show 2>/dev/null || true)"; }

kind() {
    case "$1" in
        audio-head* | audio-*) echo Audio ;;
        input-keyboard) echo Keyboard ;;
        input-mouse | input-tablet) echo Mouse ;;
        input-gaming) echo Controller ;;
        phone) echo Phone ;;
        computer) echo Computer ;;
        video-display) echo Screen ;;
        printer) echo Printer ;;
        *) echo "" ;;
    esac
}

# describe <address>: one device from `bluetoothctl info`.
describe() {
    local info name icon battery
    info=$(bluetoothctl info "$1" 2>/dev/null) || return 0
    name=$(sed -n 's/^\s*Alias: //p' <<< "$info" | head -n1)
    icon=$(sed -n 's/^\s*Icon: //p' <<< "$info" | head -n1)
    battery=$(sed -n 's/^\s*Battery Percentage: .*(\([0-9]*\)).*/\1/p' <<< "$info" | head -n1)
    jq -n --arg id "$1" --arg name "${name:-$1}" --arg kind "$(kind "$icon")" --arg battery "$battery" \
        --argjson on "$(grep -q 'Connected: yes' <<< "$info" && echo true || echo false)" \
        --argjson paired "$(grep -q 'Paired: yes' <<< "$info" && echo true || echo false)" \
        '{id: $id, name: $name, kind: $kind, battery: $battery, on: $on, paired: $paired}'
}

# devices <Paired|...>: no filter means everything seen, paired or not.
devices() { bluetoothctl devices "$@" 2>/dev/null | awk '$1 == "Device" { print $2 }'; }

case "${1:-}" in
    list)
        if [ -z "$(ls /sys/class/bluetooth 2>/dev/null)" ]; then
            echo '{"adapter": false, "power": false, "devices": []}'
            exit 0
        fi
        # Connected first, then by name, so the likely one is under the focus.
        for id in $(devices Paired); do describe "$id"; done \
            | jq -s --argjson power "$(powered && echo true || echo false)" \
                '{adapter: true, power: $power, devices: sort_by((.on | not), (.name | ascii_downcase))}'
        ;;
    connect) timeout 15 bluetoothctl connect "${2:?address}" > /dev/null ;;
    disconnect) timeout 10 bluetoothctl disconnect "${2:?address}" > /dev/null ;;
    forget) timeout 10 bluetoothctl remove "${2:?address}" > /dev/null ;;
    power) timeout 10 bluetoothctl power "${2:?on or off}" > /dev/null ;;
    scan)
        # Looks for 8 seconds, then prints what is new. The panel calls it again
        # for as long as it is open. A device with no name shows its address
        # with dashes as its alias. It is counted, not listed.
        timeout 12 bluetoothctl --timeout 8 scan on > /dev/null 2>&1 || true
        for id in $(devices); do describe "$id"; done | jq -s '
            map(select(.paired | not))
            | {found: map(select(.name | test("^([0-9A-F]{2}[-:]){5}[0-9A-F]{2}$") | not)),
               unnamed: map(select(.name | test("^([0-9A-F]{2}[-:]){5}[0-9A-F]{2}$"))) | length}'
        ;;
    answer) [ ! -p "$answers" ] || echo "${2:-no}" > "$answers" ;;
    pair)
        # {"state": "code", "code": ...}    type this on the new keyboard
        # {"state": "confirm", "code": ...} does it match? answer yes or no
        # {"state": "done"} or {"state": "failed", "error": ...}
        id=${2:?address}
        mkdir -p "${answers%/*}"
        rm -f "$answers"
        mkfifo "$answers"
        trap 'rm -f "$answers"' EXIT
        exec 3<> "$answers" # held open, so an answer can come at any time
        say() { jq -nc --arg state "$1" --arg code "${2:-}" --arg error "${3:-}" '{state: $state, code: $code, error: $error}'; }
        # bluetoothctl reads the answers as if typed. "pair" goes in first.
        echo "pair $id" >&3
        result=failed
        while IFS= read -r line; do
            case "$line" in
                *"Passkey: "*) say code "$(grep -oE '[0-9]{6}' <<< "$line" | head -n1)" ;;
                *"PIN code: "*) say code "$(grep -oE '[0-9]{4,}' <<< "$line" | head -n1)" ;;
                *"Confirm passkey "*) say confirm "$(grep -oE '[0-9]{6}' <<< "$line" | head -n1)" ;;
                *"Authorize service"*) echo yes >&3 ;;
                *"Pairing successful"*) result=paired; break ;;
                *"Failed to pair"*) break ;;
            esac
        done < <(timeout 60 stdbuf -oL bluetoothctl --agent KeyboardDisplay <&3 2>&1 \
            | stdbuf -oL tr '\r' '\n' | sed -u 's/\x1b\[[0-9;]*[A-Za-z]//g')
        echo quit >&3
        if [ "$result" = paired ]; then
            # Trusted devices may reconnect on their own from now on.
            bluetoothctl trust "$id" > /dev/null || true
            timeout 15 bluetoothctl connect "$id" > /dev/null || true
            say "done"
        else
            say failed "" "It did not answer. Keep it close and in pairing mode."
        fi
        ;;
    *) echo "bt list | connect ID | disconnect ID | forget ID | power on|off | scan | pair ID | answer yes|no" >&2; exit 2 ;;
esac
