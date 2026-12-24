#!/usr/bin/env bash
# bt: the paired Bluetooth devices, for Open (Win), where typing a name connects it.
# Adding and removing devices is done in Noctalia's own panel, Win+B.
#
# Every wait has an end: a device that is off must read as "did not answer".
# DEBUG: `bt list | jq`
set -euo pipefail

case "${1:-}" in
    list)
        bluetoothctl devices Paired 2> /dev/null | while read -r _ id name; do
            info=$(bluetoothctl info "$id" 2> /dev/null || true)
            on=false
            [[ "$info" != *"Connected: yes"* ]] || on=true
            jq -n --arg id "$id" --arg name "$name" --argjson on "$on" '{id: $id, name: $name, on: $on}'
        done | jq -s '{devices: .}'
        ;;
    connect) timeout 15 bluetoothctl connect "${2:?address}" > /dev/null ;;
    disconnect) timeout 10 bluetoothctl disconnect "${2:?address}" > /dev/null ;;
    *) echo "bt list | connect ID | disconnect ID" >&2; exit 2 ;;
esac
