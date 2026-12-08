#!/usr/bin/env bash
# Welcome: first-login setup as a checklist of steps. Niri starts it at every
# login and it exits at once after one completed run; "Welcome" in the app
# launcher (welcome --all) opens it again. Steps already done start unticked.
set -euo pipefail

state="${XDG_STATE_HOME:-$HOME/.local/state}/nixos-config"
marker="$state/welcome-done"
if [ "${1:-}" != --all ] && [ -e "$marker" ]; then exit 0; fi

title="Welcome"

# Runs a command in a terminal window and waits until that window closes.
in_terminal() {
    wezterm start --always-new-process -- sh -c "$1; echo; printf 'Press Enter to close. '; read -r _"
}

online() { [ "$(nmcli -t networking connectivity 2>/dev/null)" = full ]; }
has_bluetooth() { [ -n "$(ls /sys/class/bluetooth 2>/dev/null)" ]; }
github_ok() { gh auth status --hostname github.com >/dev/null 2>&1; }
config_ok() { [ -d "$HOME/nixos-config/.git" ]; }
opencode_ok() { [ -s "${XDG_DATA_HOME:-$HOME/.local/share}/opencode/auth.json" ]; }

# tick <done-test> <id> <label>: a checklist row, ticked when the step is not done.
rows=()
tick() {
    if "$1"; then rows+=(FALSE "$2" "$3 (done)"); else rows+=(TRUE "$2" "$3"); fi
}
tick online wifi "Connect to Wi-Fi"
if has_bluetooth; then rows+=(FALSE bluetooth "Pair Bluetooth devices"); fi
tick github_ok github "Sign in to GitHub: gh, git push over SSH"
tick config_ok config "Get this system's configuration into ~/nixos-config"
tick opencode_ok opencode "Sign in to an AI provider for opencode"

steps=$(zenity --list --checklist --title "$title" --width 520 --height 400 \
    --text "Pick what to set up now. Each step opens its own window." \
    --column "" --column id --column Step --hide-column 2 --print-column 2 --separator " " \
    "${rows[@]}") || exit 0

for step in $steps; do
    case "$step" in
        wifi)
            # nmtui handles every network type (WPA3, hidden, enterprise).
            # Later, the network icon in the bar does the same.
            in_terminal "nmtui connect"
            ;;
        bluetooth)
            blueman-manager || true
            ;;
        github)
            if ! online; then
                zenity --warning --title "$title" --text "No internet connection, skipping GitHub." || true
                continue
            fi
            # gh creates an SSH key, uploads it and signs in through the browser.
            in_terminal "gh auth login --hostname github.com --git-protocol ssh --web"
            ;;
        config)
            # Needs the GitHub sign-in above; Settings > System configuration uses it.
            in_terminal "gh repo clone khoryz666/nixos-config ~/nixos-config"
            ;;
        opencode)
            in_terminal "opencode auth login"
            ;;
    esac
done

mkdir -p "$state"
date -Iseconds > "$marker"
zenity --info --title "$title" --width 440 --text "All set.

Super+D  open an app
Super+T  terminal
Super+E  files
Super+X  settings, updates, this system's configuration
Super+Shift+/  every shortcut, searchable
Ctrl+Alt+Delete  lock, log out, restart, shut down

Run Welcome from the app launcher to see this again." || true
