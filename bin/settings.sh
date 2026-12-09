#!/usr/bin/env bash
# Settings: one window that opens every settings tool on this system, like
# Mint's System Settings. Super+X, the power-user menu key on Windows, opens it.
set -euo pipefail

title="Settings"
repo="$HOME/nixos-config"

in_terminal() {
    wezterm start --always-new-process -- sh -c "$1; echo; printf 'Press Enter to close. '; read -r _"
}

# "Last update: <when> (<result>). Next: <when>." from the nixos-upgrade units.
update_status() {
    local last result next
    last=$(systemctl show nixos-upgrade.service -p ExecMainExitTimestamp --value)
    result=$(systemctl show nixos-upgrade.service -p Result --value)
    next=$(systemctl show nixos-upgrade.timer -p NextElapseUSecRealtime --value)
    echo "Last system update: ${last:-never} (${result:-unknown}). Next: ${next:-not scheduled}."
}

updates() {
    local pick
    pick=$(zenity --list --title "Updates" --width 560 --height 300 \
        --text "$(update_status)
Updates run by themselves every day from this repo's pinned lock file, and
Flatpak apps right after. Each update is a boot menu entry, so an older one
can be started from the boot menu if something breaks." \
        --column id --column Action --hide-column 1 --print-column 1 \
        now "Update everything now" \
        log "Show the last update's log") || return 0
    case "$pick" in
        now)
            # Starting a system service asks for the password through polkit.
            in_terminal "echo 'Updating the system, this can take a while...'; systemctl start nixos-upgrade.service && echo 'System updated.'; flatpak update --user --noninteractive -y; systemctl start flatpak-update.service && echo 'Flatpak apps updated.'"
            ;;
        log) in_terminal "journalctl -u nixos-upgrade.service -n 200 --no-pager" ;;
    esac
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
$(cat "$repo/.git/sync-status" 2>/dev/null | sed 's/^/Last sync: /')
Changes are committed and pushed to main at shutdown. CI moves the tested
commit to the deploy branch, and every machine picks it up at its next daily
update." \
        --column id --column Action --hide-column 1 --print-column 1 \
        edit "Open it in VSCodium" \
        apply "Apply my changes to this computer now" \
        push "Commit and push now") || return 0
    case "$pick" in
        edit) codium "$repo" ;;
        apply) in_terminal "sudo nixos-rebuild switch --flake '$repo'" ;;
        push) in_terminal "config-sync push && cat '$repo/.git/sync-status'" ;;
    esac
}

about() {
    zenity --info --title "About this computer" --width 480 --text "$(
        printf 'Computer name: %s\n' "$(hostname)"
        printf 'NixOS %s\n' "$(nixos-version)"
        printf 'Kernel %s\n\n' "$(uname -r)"
        update_status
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
        software "Software (Flathub apps)" \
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
        software) gnome-software & ;;
        config) configuration ;;
        password) in_terminal "passwd" ;;
        shortcuts) shortcuts & ;;
        welcome) welcome --all & ;;
        about) about ;;
    esac
done
