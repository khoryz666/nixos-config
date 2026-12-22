#!/usr/bin/env bash
# Settings: one window that opens every settings tool on this system, like
# Mint's System Settings. Win+X, the power-user menu key on Windows, opens it.
# Network, Bluetooth, sound, power and the desktop itself open Noctalia's own
# panels and settings window. `settings updates` runs only the update step.
set -euo pipefail

title="Settings"
repo="$HOME/nixos-config"

in_terminal() {
    wezterm start --always-new-process -- sh -c "$1; echo; printf 'Press Enter to close. '; read -r _"
}

# Fetch new package versions and rebuild. Nothing is committed; Win+Shift+S
# saves the new flake.lock with the next change.
updates() {
    # The rebuild would switch in uncommitted edits, skipping Win+Shift+S's checks.
    if [ -n "$(git -C "$repo" status --porcelain)" ]; then
        zenity --error --title "Updates" --width 520 \
            --text "$repo has uncommitted changes. Commit them with Win+Shift+S or discard them first." || true
        return 0
    fi
    zenity --question --title "Updates" --width 520 \
        --text "Fetch the newest package versions (nix flake update) and rebuild this machine now? This can take a while." \
        || return 0
    # A failed rebuild puts the old flake.lock back, so Win+Shift+S still builds.
    in_terminal "(
        cd '$repo' || exit 1
        old=\$(mktemp); cp flake.lock \"\$old\"
        echo 'Fetching updates...'
        nix flake update || exit 1
        echo; echo 'Rebuilding...'
        if ! sudo nixos-rebuild switch --flake '$repo'; then
            cp \"\$old\" flake.lock
            echo; echo 'Rebuild failed; flake.lock is back to the previous package versions.'
            exit 1
        fi
        echo; echo 'Updating Flatpak apps...'
        sudo flatpak update --noninteractive -y
        echo; echo 'Run Win+Shift+S to commit and push the new flake.lock.'
    )"
}

configuration() {
    local pick
    pick=$(zenity --list --title "System configuration" --width 560 --height 300 \
        --text "Programs, settings and shortcuts for this whole system live in ~/nixos-config.
Win+Shift+S shows the diff, commits, pushes and rebuilds." \
        --column id --column Action --hide-column 1 --print-column 1 \
        edit "Open it in VSCodium" \
        apply "Show diff, commit, push and rebuild now" \
        update "Fetch package updates and rebuild now") || return 0
    case "$pick" in
        edit) codium "$repo" ;;
        apply) in_terminal "apply" ;;
        update) updates ;;
    esac
}

about() {
    zenity --info --title "About this computer" --width 480 --text "$(
        printf 'Computer name: %s\n' "$(hostname)"
        printf 'NixOS %s\n' "$(nixos-version)"
        printf 'Kernel %s\n' "$(uname -r)"
    )" || true
}

if [ "${1:-}" = updates ]; then
    updates
    exit 0
fi

while :; do
    pick=$(zenity --list --title "$title" --width 460 --height 760 \
        --text "Pick a setting." --column id --column Setting --hide-column 1 --print-column 1 \
        wifi "Wi-Fi and network" \
        bluetooth "Bluetooth" \
        sound "Sound" \
        power "Battery and power mode" \
        displays "Displays (until logout)" \
        desktop "Desktop: bar, theme, wallpaper, lock screen, night light" \
        wallpaper "Wallpaper (browse Wallhaven)" \
        printers "Printers" \
        disks "USB drives" \
        restore "Restore files from a snapshot" \
        backup "Back up now (USB drive)" \
        updates "Updates" \
        config "System configuration: programs and settings" \
        password "Change password" \
        fingerprint "Add a fingerprint" \
        shortcuts "Keyboard shortcuts (all of them, searchable)" \
        welcome "Welcome: sign-ins and first-time app setup" \
        about "About this computer") || exit 0
    case "$pick" in
        wifi) noctalia msg panel-toggle control-center network ;;
        bluetooth) noctalia msg panel-toggle control-center bluetooth ;;
        sound) noctalia msg panel-toggle control-center audio ;;
        power) noctalia msg panel-toggle control-center power ;;
        displays) noctalia msg panel-toggle raycursive/niri-displays:panel ;;
        desktop) noctalia msg settings-open ;;
        wallpaper) noctalia msg panel-toggle noctalia/wallhaven:browser ;;
        printers) system-config-printer & ;;
        disks) noctalia msg panel-toggle rylos/usb-manager:panel ;;
        # Hourly, daily, weekly and monthly snapshots of / and /home (snapper).
        restore) btrfs-assistant-launcher & ;;
        backup) in_terminal "backup-setup" ;;
        updates) updates ;;
        config) configuration ;;
        password) in_terminal "passwd && rm -f /run/first-password/$USER" ;;
        fingerprint) in_terminal "echo 'Touch the reader until it says enroll-completed.'; fprintd-enroll" ;;
        shortcuts) noctalia msg panel-toggle kenn/keybind-cheatsheet:cheatsheet ;;
        welcome) welcome --all & ;;
        about) about ;;
    esac
done
