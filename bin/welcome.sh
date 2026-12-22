#!/usr/bin/env bash
# welcome: what Setup (noctalia/plugins/desk/setup.luau) does behind its screens.
# niri starts plain `welcome` at every login. It opens Setup until Setup is done.
#
# INTENT
# - Four things are needed before a new laptop is useful: a real password, the
#   network, GitHub (so it can save), and five keys. Setup asks for those only.
# - Everything else is optional, has its own `step` here and never blocks.
# - Whether a step is done is read from the system, never remembered. Setup then
#   shows the truth after a reinstall, a restore or a change made by hand.
# - Passwords arrive in a file only the user can read, deleted on first read. An
#   argument would be visible to every program that lists processes.
#
# DEBUG: `welcome status | jq`. To see Setup again: `welcome --all`.
set -euo pipefail

state="${XDG_STATE_HOME:-$HOME/.local/state}/nixos-config"
marker="$state/welcome-done"

in_terminal() {
    setsid -f wezterm start --always-new-process -- sh -c "$1; echo; printf 'Press Enter to close. '; read -r _" > /dev/null 2>&1
}
open_setup() { noctalia msg panel-open hongye/desk:setup; }
yes_no() { if "$@"; then echo true; else echo false; fi; }

online() { [ "$(nmcli -t networking connectivity 2>/dev/null)" = full ]; }
# Flag left at boot by modules/system.nix while the password is still the first one.
password_ok() { [ ! -e "/run/first-password/$USER" ]; }
github_ok() { gh auth status --hostname github.com > /dev/null 2>&1; }
# Read whole, then searched: under pipefail, grep -q stopping early can make
# fprintd-list fail on a closed pipe and turn a yes into a no.
fingers() { fprintd-list "$USER" 2>/dev/null || true; }
has_fingerprint() { grep -q '^Using device' <<< "$(fingers)"; }
fingerprint_ok() { grep -q ' - #' <<< "$(fingers)"; }
# Each device is listed again under every folder it shares, and the defaults hold
# an empty one, so distinct ids are counted. This laptop is one of them.
files_ok() { [ "$(grep -o '<device id="[^"]\+"' "$HOME/.config/syncthing/config.xml" 2>/dev/null | sort -u | wc -l)" -gt 1 ]; }
backup_ok() { [ -s /etc/restic/password ]; }
ai_ok() { [ -s "${XDG_DATA_HOME:-$HOME/.local/share}/opencode/auth.json" ] && [ -s "$HOME/.claude/.credentials.json" ]; }

# Reads a secret once and removes it.
take() {
    local value
    value=$(cat -- "$1")
    rm -f -- "$1"
    printf '%s' "$value"
}

case "${1:-}" in
    "")
        [ ! -e "$marker" ] || exit 0
        # niri starts this at the same moment as Noctalia, so wait for the panel
        # to exist. A minute covers a slow first boot.
        for _ in $(seq 60); do
            if open_setup > /dev/null 2>&1; then exit 0; fi
            sleep 1
        done
        ;;
    --all) open_setup ;;
    finish)
        mkdir -p "$state"
        date -Iseconds > "$marker"
        ;;
    status)
        jq -n --argjson password "$(yes_no password_ok)" --argjson wifi "$(yes_no online)" \
            --argjson github "$(yes_no github_ok)" --argjson reader "$(yes_no has_fingerprint)" \
            --argjson fingerprint "$(yes_no fingerprint_ok)" --argjson files "$(yes_no files_ok)" \
            --argjson backup "$(yes_no backup_ok)" --argjson ai "$(yes_no ai_ok)" \
            '{password: $password, wifi: $wifi, github: $github, reader: $reader,
              fingerprint: $fingerprint, files: $files, backup: $backup, ai: $ai}'
        ;;
    password)
        # The old password is known: it is the first one from modules/system.nix.
        # passwd (not chpasswd) is used so that PAM also re-encrypts the keyring,
        # and it needs no root.
        new=$(take "${2:?file with the new password}")
        if output=$(printf '%s\n%s\n%s\n' changeme "$new" "$new" | passwd 2>&1); then
            rm -f "/run/first-password/$USER"
        else
            # passwd says why on its last useful line, such as "too short".
            grep -iE 'bad|short|simpl|match|common|same|dictionary' <<< "$output" | tail -n1 | sed 's/^BAD PASSWORD: //' >&2 \
                || echo "That password was not accepted." >&2
            exit 1
        fi
        ;;
    wifi-list)
        # Strongest first, one line for each network name. nmcli escapes ":" in
        # names, so the name is read last and unescaped.
        nmcli -t -f ACTIVE,SIGNAL,SECURITY,SSID dev wifi list --rescan "${2:-auto}" 2>/dev/null \
            | awk -F: '{ name = $0; sub(/^[^:]*:[^:]*:[^:]*:/, "", name); gsub(/\\:/, ":", name)
                if (name != "" && !seen[name]++) print $1 "\t" $2 "\t" $3 "\t" name }' \
            | jq -R 'split("\t") | {on: (.[0] == "yes"), signal: (.[1] | tonumber), locked: (.[2] != ""), name: .[3]}' \
            | jq -s 'sort_by((.on | not), -.signal) | .[0:6]'
        ;;
    wifi-join)
        name=${2:?network}
        if [ -z "${3:-}" ]; then
            nmcli --wait 25 dev wifi connect "$name" > /dev/null
            exit
        fi
        # A rejected password makes NetworkManager ask password agents for a new
        # one, and Noctalia's answers by opening its own network panel over
        # Setup. nmcli answers first while it holds the password in a
        # passwd-file, so a wrong one fails here and Setup says so. The profile
        # starts without autoconnect, or NetworkManager could try it on its own
        # and ask Noctalia. One that failed is removed.
        # nmcli takes the password as an argument only. It is visible in the
        # process list for a moment, on a laptop with one user.
        pass=$(take "$3")
        security=$(nmcli -t -f SECURITY,SSID dev wifi list --rescan no 2>/dev/null \
            | awk -F: -v want="$name" '{ n = $0; sub(/^[^:]*:/, "", n); gsub(/\\:/, ":", n); if (n == want) { print $1; exit } }')
        key=wpa-psk
        if [[ "$security" == *WPA3* && "$security" != *WPA2* ]]; then key=sae; fi
        answer=$(mktemp -p "${XDG_RUNTIME_DIR:-/tmp}")
        trap 'rm -f "$answer"' EXIT
        printf '802-11-wireless-security.psk:%s\n' "$pass" > "$answer"
        nmcli connection delete id "$name" > /dev/null 2>&1 || true
        nmcli connection add type wifi con-name "$name" ssid "$name" connection.autoconnect no \
            wifi-sec.key-mgmt "$key" wifi-sec.psk "$pass" > /dev/null
        if ! nmcli --wait 25 connection up id "$name" passwd-file "$answer" > /dev/null 2>&1; then
            nmcli connection delete id "$name" > /dev/null 2>&1 || true
            echo "Could not join $name." >&2
            exit 1
        fi
        nmcli connection modify id "$name" connection.autoconnect yes
        ;;
    github)
        # Streams JSON lines: {"state": "code", "code": ...}, then done or failed.
        # gh without a terminal prints the code and waits, but does not make an
        # SSH key, so that part is done here. Saving pushes over SSH.
        say() { jq -nc --arg state "$1" --arg code "${2:-}" '{state: $state, code: $code}'; }
        key="$HOME/.ssh/id_ed25519"
        if [ ! -e "$key" ]; then
            mkdir -p "$HOME/.ssh" && chmod 700 "$HOME/.ssh"
            ssh-keygen -q -t ed25519 -N "" -C "$(save machine)" -f "$key"
        fi
        while IFS= read -r line; do
            code=$(grep -oE '[A-Z0-9]{4}-[A-Z0-9]{4}' <<< "$line" || true)
            [ -z "$code" ] || say code "$code"
        done < <(gh auth login --hostname github.com --git-protocol ssh --skip-ssh-key --web \
            --scopes admin:public_key < /dev/null 2>&1)
        if github_ok; then
            gh ssh-key add "$key.pub" --title "$(save machine)" > /dev/null 2>&1 || true # already there is fine
            checkout || true # link ~/nixos-config to its history now, not at next login
            say "done"
        else
            say failed
        fi
        ;;
    step)
        case "${2:-}" in
            fingerprint) in_terminal "echo 'Touch the reader until it says enroll-completed.'; fprintd-enroll" ;;
            files) xdg-open "http://127.0.0.1:8384/" > /dev/null 2>&1 ;;
            backup) in_terminal "backup-setup" ;;
            ai) in_terminal "opencode auth login; echo 'Next is Claude Code. Sign in, then type /exit.'; claude" ;;
            apps)
                for app in google-chrome-stable Telegram discord; do setsid -f "$app" > /dev/null 2>&1 || true; done
                ;;
            *) echo "welcome step fingerprint | files | backup | ai | apps" >&2; exit 2 ;;
        esac
        ;;
    *) echo "welcome [--all] | status | finish | password FILE | wifi-list | wifi-join NAME [FILE] | github | step NAME" >&2; exit 2 ;;
esac
