#!/usr/bin/env bash
# Welcome: first-login setup as a checklist of steps. Niri starts it at every
# login and it exits at once after one completed run; "Welcome" in the app
# launcher (welcome --all) opens it again. Steps already done start unticked.
set -euo pipefail

state="${XDG_STATE_HOME:-$HOME/.local/state}/nixos-config"
marker="$state/welcome-done"
# `welcome <step>` runs only that step, for Settings, and leaves the marker alone.
one=
case "${1:-}" in
    --all) ;;
    "") [ ! -e "$marker" ] || exit 0 ;;
    *) one=$1 ;;
esac

title="Welcome"

# Runs a command in a terminal window and waits until that window closes.
in_terminal() {
    wezterm start --always-new-process -- sh -c "$1; echo; printf 'Press Enter to close. '; read -r _"
}

online() { [ "$(nmcli -t networking connectivity 2>/dev/null)" = full ]; }
has_bluetooth() { [ -n "$(ls /sys/class/bluetooth 2>/dev/null)" ]; }
github_ok() { gh auth status --hostname github.com >/dev/null 2>&1; }
opencode_ok() { [ -s "${XDG_DATA_HOME:-$HOME/.local/share}/opencode/auth.json" ]; }
claude_ok() { [ -s "$HOME/.claude/.credentials.json" ]; }
syncthing_ok() { [ "$(grep -c '<device id=' "$HOME/.config/syncthing/config.xml" 2>/dev/null || true)" -gt 1 ]; }
backup_ok() { [ -s /etc/restic/password ]; }
has_fingerprint() { fprintd-list "$USER" 2>/dev/null | grep -q '^Using device'; }
fingerprint_ok() { fprintd-list "$USER" 2>/dev/null | grep -q ' - #'; }
# Flag left at boot by modules/system.nix while the password is still the first one.
password_ok() { [ ! -e "/run/first-password/$USER" ]; }

# tick <done-test> <id> <label>: a checklist row, ticked when the step is not done.
rows=()
tick() {
    if "$1"; then rows+=(FALSE "$2" "$3 (done)"); else rows+=(TRUE "$2" "$3"); fi
}
tick password_ok password "Change your password (it is still the first one)"
tick online wifi "Connect to Wi-Fi"
if has_bluetooth; then rows+=(FALSE bluetooth "Pair Bluetooth devices"); fi
if has_fingerprint; then tick fingerprint_ok fingerprint "Add a fingerprint for sudo, admin prompts and the lock screen"; fi
tick github_ok github "Sign in to GitHub: gh, git push over SSH"
tick opencode_ok opencode "Sign in to an AI provider for opencode"
tick claude_ok claude "Sign in to Claude Code"
tick syncthing_ok files "Restore files from your other machine (Syncthing)"
tick backup_ok backup "Back up this machine to the USB drive"
rows+=(TRUE apps "Open apps that need a sign-in: Steam, Chrome, Telegram and more")

if [ -n "$one" ]; then
    steps=$one
else steps=$(zenity --list --checklist --title "$title" --width 560 --height 520 \
    --text "Pick what to set up now. Each step opens its own window." \
    --column "" --column id --column Step --hide-column 2 --print-column 2 --separator " " \
    "${rows[@]}") || exit 0
fi

for step in $steps; do
    case "$step" in
        password)
            in_terminal "passwd && rm -f /run/first-password/$USER"
            ;;
        wifi)
            # Noctalia's network panel asks for the Wi-Fi password itself. Wait
            # for OK, because the GitHub step needs the connection.
            noctalia msg panel-toggle control-center network || true
            zenity --info --title "$title" --width 420 --text "Pick your network in the panel, then press OK." || true
            ;;
        bluetooth)
            noctalia msg panel-toggle control-center bluetooth || true
            zenity --info --title "$title" --width 420 --text "Pair your devices in the panel, then press OK." || true
            ;;
        fingerprint)
            in_terminal "echo 'Touch the reader until it says enroll-completed.'; fprintd-enroll"
            ;;
        github)
            if ! online; then
                zenity --warning --title "$title" --text "No internet connection, skipping GitHub." || true
                continue
            fi
            # gh creates an SSH key, uploads it and signs in through the browser.
            # The same key lets Win+Shift+S push ~/nixos-config.
            in_terminal "gh auth login --hostname github.com --git-protocol ssh --web"
            ;;
        files)
            # The Syncthing service from software.nix is already running.
            xdg-open "http://127.0.0.1:8384/" >/dev/null 2>&1 || true
            zenity --info --title "$title" --width 460 --text "In Syncthing, add this computer to the other machine's device list, then share the folder.
The files arrive in ~/Documents." || true
            ;;
        backup)
            in_terminal "backup-setup"
            ;;
        opencode)
            in_terminal "opencode auth login"
            ;;
        claude)
            # The first start walks through the theme and the sign-in.
            in_terminal "echo 'Follow the sign-in, then type /exit.'; claude"
            ;;
        apps)
            # Each app opens in its own window and stays open; sign in at any pace.
            apps=$(zenity --list --checklist --title "$title" --width 560 --height 520 \
                --text "These apps keep their own accounts. Pick the ones to open now.
Steam: for Windows games, turn on Settings > Compatibility > Steam Play for all titles.
WhatsApp, Teams and other web apps: open the site in Chrome, then
menu > Cast, save and share > Install page as app. It then shows in the launcher." \
                --column "" --column cmd --column App --hide-column 2 --print-column 2 --separator " " \
                TRUE steam "Steam" \
                TRUE google-chrome-stable "Google Chrome (sync bookmarks and passwords)" \
                TRUE Telegram "Telegram" \
                TRUE discord "Discord" \
                FALSE zoom "Zoom" \
                FALSE obsidian "Obsidian (open or create a vault)" \
                FALSE zotero "Zotero (sync library)" \
                FALSE codium "VSCodium") || continue
            for app in $apps; do
                setsid -f "$app" >/dev/null 2>&1 || true
            done
            ;;
    esac
done

[ -z "$one" ] || exit 0
mkdir -p "$state"
date -Iseconds > "$marker"
zenity --info --title "$title" --width 440 --text "All set.

Win+D  open an app
Win+T  terminal
Win+E  files
Win+X  settings, updates, this system's configuration
Win+Shift+S  save and apply: commit, push, rebuild
Win+Shift+/  every shortcut, searchable
Ctrl+Alt+Delete  lock, log out, restart, shut down

Run Welcome from the app launcher to see this again." || true
