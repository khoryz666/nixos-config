#!/usr/bin/env bash
# Settings: one window that opens every settings tool on this system, like
# Mint's System Settings. Super+X, the power-user menu key on Windows, opens it.
set -euo pipefail

title="Settings"
repo="$HOME/nixos-config"

in_terminal() {
    wezterm start --always-new-process -- sh -c "$1; echo; printf 'Press Enter to close. '; read -r _"
}

# Fetch new package versions and rebuild. Nothing is committed; Super+Shift+S
# saves the new flake.lock with the next change.
updates() {
    zenity --question --title "Updates" --width 520 \
        --text "Fetch the newest package versions (nix flake update) and rebuild this machine now? This can take a while." \
        || return 0
    in_terminal "cd '$repo'; echo 'Fetching updates...'; nix flake update && echo; echo 'Rebuilding...'; sudo nixos-rebuild switch --flake '$repo' && echo; echo 'Updating Flatpak apps...'; sudo flatpak update --noninteractive -y; echo; echo 'Run Super+Shift+S to commit and push the new flake.lock.'"
}

power_mode() {
    local current mode
    current=$(powerprofilesctl get)
    mode=$(zenity --list --title "Power mode" --text "Now: $current" --column Mode \
        power-saver balanced performance) || return 0
    powerprofilesctl set "$mode"
}

configuration() {
    local pick
    pick=$(zenity --list --title "System configuration" --width 560 --height 300 \
        --text "Programs, settings and shortcuts for this whole system live in ~/nixos-config.
Super+Shift+S shows the diff, commits, pushes and rebuilds." \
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

while :; do
    pick=$(zenity --list --title "$title" --width 460 --height 640 \
        --text "Pick a setting." --column id --column Setting --hide-column 1 --print-column 1 \
        wifi "Wi-Fi and network" \
        bluetooth "Bluetooth" \
        sound "Sound" \
        displays "Displays (until logout)" \
        printers "Printers" \
        disks "Disks and USB drives" \
        power "Power mode" \
        wallpaper "New wallpaper" \
        updates "Updates" \
        backup "Back up now (USB drive)" \
        config "System configuration: programs and settings" \
        password "Change password" \
        shortcuts "Keyboard shortcuts (all of them, searchable)" \
        welcome "Welcome: sign-ins and first-time app setup" \
        about "About this computer") || exit 0
    case "$pick" in
        wifi) in_terminal "nmtui" ;;
        bluetooth) blueman-manager & ;;
        sound) pavucontrol & ;;
        displays) wdisplays & ;;
        printers) system-config-printer & ;;
        disks) gnome-disks & ;;
        power) power_mode ;;
        wallpaper) wallpaper & ;;
        updates) updates ;;
        backup) in_terminal "backup-setup" ;;
        config) configuration ;;
        password) in_terminal "passwd" ;;
        shortcuts) shortcuts & ;;
        welcome) welcome --all & ;;
        about) about ;;
    esac
done
