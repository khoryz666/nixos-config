#!/usr/bin/env bash
# setup: the first minutes on a new laptop, as one list in a terminal.
#
# INTENT
# - One window. A panel on top of everything hid the password boxes, terminals and
#   browsers its own steps opened. Here a step runs in the same terminal, and only
#   sign-ins that need a browser open one beside it.
# - The list always tells the truth. It is read again after every step, from the
#   system itself, so it is right after a reinstall, a restore or a change by hand.
#   Two steps leave no trace to read (keys, apps). Those are remembered in $state.
# - Leaving halfway is fine. It opens at login until the password and GitHub are
#   done, because without those the laptop is not safe and cannot save.
# - A finished step can be opened again, to change it.
# - A step that fails or is stopped with Ctrl+C returns to the list.
#
# TO ADD A STEP: a line in STEPS, functions done_NAME and do_NAME.
# DEBUG: `setup status` prints what the list sees. `setup wifi` runs one step.
set -euo pipefail

state="${XDG_STATE_HOME:-$HOME/.local/state}/nixos-config"
class=com.mitchellh.ghostty.setup # the key line knows Setup by this name

# name | title | needed or optional | what it is for
STEPS=(
    "password|Password|needed|Logs you in and approves changes"
    "wifi|Wi-Fi|needed|Go online"
    "github|GitHub|needed|Lets this laptop save your system"
    "keys|Five keys|needed|All you need to get around"
    "fingerprint|Fingerprint|optional|Unlock and approve with a touch"
    "files|Documents|optional|Bring them from your other laptop"
    "backup|Backup|optional|Copy this laptop to a USB drive"
    "ai|AI tools|optional|Sign in to opencode and Claude Code"
    "apps|Apps|optional|Sign in to Chrome, Telegram and Discord"
)

# ------------------------------------------------------------------ is it done

# Read whole, then searched: under pipefail, grep -q stopping early can make
# fprintd-list fail on a closed pipe and turn a yes into a no.
fingers() { fprintd-list "$USER" 2> /dev/null || true; }
# opencode keeps sign-ins in its database now; auth.json is where older versions
# kept them. `opencode auth list` would need its background service, and is slow.
opencode_ok() {
    local dir="${XDG_DATA_HOME:-$HOME/.local/share}/opencode"
    [ -s "$dir/auth.json" ] && return 0
    [ -e "$dir/opencode.db" ] || return 1
    [ "$(sqlite3 -readonly -cmd '.timeout 2000' "$dir/opencode.db" 'select count(*) from credential' 2> /dev/null)" -gt 0 ] 2> /dev/null
}
claude_ok() { [ -s "$HOME/.claude/.credentials.json" ]; }

# Flag left at boot by modules/system.nix while the password is still the first one.
done_password() { [ ! -e "/run/first-password/$USER" ]; }
done_wifi() { [ "$(nmcli -t networking connectivity 2> /dev/null)" = full ]; }
# Reads the saved sign-in. `gh auth status` would ask GitHub, and say no offline.
done_github() { gh auth token --hostname github.com > /dev/null 2>&1; }
done_keys() { [ -e "$state/did-keys" ]; }
done_fingerprint() { grep -q ' - #' <<< "$(fingers)"; }
done_files() { [ "$(restore status 2> /dev/null | jq .paired)" = true ]; }
done_backup() { [ -s /var/lib/backup-usb/last ]; } # written when a backup has finished
done_ai() { opencode_ok && claude_ok; }
done_apps() { [ -e "$state/did-apps" ]; }

is_done() { "done_$1"; }
remember() { mkdir -p "$state" && touch "$state/did-$1"; }

# --------------------------------------------------------------------- screen

export GUM_CHOOSE_CURSOR_FOREGROUND=4 GUM_CHOOSE_HEADER_FOREGROUND="" GUM_CHOOSE_SHOW_HELP=false
export GUM_CHOOSE_SELECTED_FOREGROUND="" GUM_INPUT_SHOW_HELP=false GUM_CONFIRM_SHOW_HELP=false
export GUM_CONFIRM_SELECTED_BACKGROUND=4 GUM_CONFIRM_PROMPT_FOREGROUND=""
export GUM_INPUT_CURSOR_FOREGROUND=4 GUM_INPUT_PROMPT_FOREGROUND=""

heading() { printf '\n\033[1m%s\033[0m\n\n' "$1"; }
pause() { printf '\n%s ' "${1:-Press Enter to go back.}"; read -r _ || true; }
secret() { gum input --password --placeholder "" --prompt "$1: "; }
# Apart from this terminal, so closing Setup does not close the browser.
browse() { setsid -f xdg-open "$1" > /dev/null 2>&1 < /dev/null; }

# ---------------------------------------------------------------------- steps

do_password() {
    local new again output
    if done_password; then
        passwd
        return
    fi
    echo "This replaces the first one, changeme. The disk passphrase stays as it is."
    echo
    while :; do
        new=$(secret "New password") || return 1
        again=$(secret "Again") || return 1
        if [ -z "$new" ]; then
            echo "Type a password."
        elif [ "$new" != "$again" ]; then
            echo "The two are not the same."
        # The old one is known: it is the first one from modules/system.nix.
        elif output=$(printf '%s\n%s\n%s\n' changeme "$new" "$new" | passwd 2>&1); then
            rm -f "/run/first-password/$USER"
            return 0
        else
            # passwd says why on its last useful line, such as "too short".
            grep -iE 'bad|short|simpl|match|common|same|dictionary|unchanged' <<< "$output" | tail -n1 | sed 's/^BAD PASSWORD: //' \
                || echo "That password was not accepted."
        fi
    done
}

# Strongest first, one line for each network: security, tab, name. nmcli escapes
# ":" in names, so the name is read last and unescaped.
networks() {
    nmcli -t -f SIGNAL,SECURITY,SSID dev wifi list --rescan auto 2> /dev/null | sort -t: -k1,1nr \
        | awk -F: '{ name = $0; sub(/^[^:]*:[^:]*:/, "", name); gsub(/\\:/, ":", name)
            if (name != "" && !seen[name]++) print $2 "\t" name }'
}

# NetworkManager asks password agents again after a wrong password, and Noctalia
# would open its own box. nmcli answers first while it holds the password in a
# passwd-file. The profile starts without autoconnect for the same reason, and
# one that failed is removed. nmcli takes the password as an argument only: it is
# visible in the process list for a moment, on a laptop with one user.
join() {
    local name=$1 security=$2 pass=$3 key=wpa-psk answer ok=0
    if [[ "$security" == *WPA3* && "$security" != *WPA2* ]]; then key=sae; fi
    answer=$(mktemp -p "${XDG_RUNTIME_DIR:-/tmp}")
    printf '802-11-wireless-security.psk:%s\n' "$pass" > "$answer"
    nmcli connection delete id "$name" > /dev/null 2>&1 || true
    nmcli connection add type wifi con-name "$name" ssid "$name" connection.autoconnect no \
        wifi-sec.key-mgmt "$key" wifi-sec.psk "$pass" > /dev/null \
        && nmcli --wait 25 connection up id "$name" passwd-file "$answer" > /dev/null 2>&1 || ok=1
    rm -f "$answer"
    if [ "$ok" = 0 ]; then
        nmcli connection modify id "$name" connection.autoconnect yes
    else
        nmcli connection delete id "$name" > /dev/null 2>&1 || true
    fi
    return "$ok"
}

do_wifi() {
    local list name security pass
    echo "Looking for networks."
    list=$(networks)
    [ -n "$list" ] || { echo "Nothing found. Check that Wi-Fi is on."; return 1; }
    name=$(cut -f2- <<< "$list" | gum choose --height 12 --header "") || return 1
    security=$(awk -F '\t' -v want="$name" '{ n = $0; sub(/^[^\t]*\t/, "", n) } n == want { print $1; exit }' <<< "$list")
    if [ -z "$security" ]; then
        nmcli --wait 25 dev wifi connect "$name" > /dev/null || { echo "Could not join $name."; return 1; }
        return 0
    fi
    if [[ "$security" == *802.1X* ]]; then
        echo "$name also asks for a user name, as work and university networks do."
        echo "Setup cannot join those. Use another network, or your phone's hotspot, for now."
        return 1
    fi
    pass=$(secret "Password for $name") || return 1
    [ -n "$pass" ] || return 1
    echo "Joining $name."
    join "$name" "$security" "$pass" || { echo "Could not join $name. Check the password."; return 1; }
}

do_github() {
    local key="$HOME/.ssh/id_ed25519"
    done_wifi || { echo "GitHub needs the internet. Do Wi-Fi first."; return 1; }
    if done_github; then
        gum confirm --default=false "Already signed in. Sign in again?" || return 0
    fi
    echo "Your system lives there. The browser opens beside this window."
    echo "Win Left comes back here."
    echo
    # Plain text storage: there is no keyring (see modules/system.nix).
    GH_BROWSER="setup browse" gh auth login --hostname github.com --git-protocol ssh --skip-ssh-key --web \
        --scopes admin:public_key --insecure-storage || return 1
    # gh does not make an SSH key here, and saving pushes over SSH.
    if [ ! -e "$key" ]; then
        mkdir -p "$HOME/.ssh" && chmod 700 "$HOME/.ssh"
        ssh-keygen -q -t ed25519 -N "" -C "$(save machine)" -f "$key" || return 1
    fi
    gh ssh-key add "$key.pub" --title "$(save machine)" > /dev/null 2>&1 || true # already there is fine
    checkout || true # link ~/nixos-config to its history now, not at next login
}

do_keys() {
    cat << 'KEYS'
Win T       Open a terminal
Win E       Open your files
Win Left    Go to the window on the left
Win R       Change the width of a window
Win Q       Close a window

Win on its own opens any app. The line at the bottom shows the keys you can use.
Caps Lock works as a second Win.

Try them now, then come back with Win Left.
KEYS
    echo
    gum confirm "Got them?" || return 1
    remember keys
}

do_fingerprint() {
    grep -q '^Using device' <<< "$(fingers)" || { echo "No fingerprint reader found."; return 1; }
    echo "Use your right index finger. Touch and lift until it says enroll-completed."
    echo
    fprintd-enroll || return 1
}

do_files() {
    cat << 'FILES'
Syncthing opens in the browser. Have both laptops on and online.

1. Add Remote Device: the ID of the other laptop. It is there under Actions, Show ID.
2. Add Folder: the path is ~/Documents. Under Sharing, tick the other laptop.
3. On the other laptop, accept both questions. The path there is ~/Documents too.
FILES
    browse "http://127.0.0.1:8384/"
    pause "Press Enter when you are done."
}

do_backup() { backup-setup; }

do_ai() {
    opencode_ok || opencode auth login || return 1
    if ! claude_ok; then
        echo "Next is Claude Code. Sign in, then type /exit."
        claude || return 1
    fi
}

do_apps() {
    local app
    for app in google-chrome-stable Telegram discord; do
        setsid -f "$app" > /dev/null 2>&1 < /dev/null || true
    done
    echo "They open beside this window. Win Left comes back here."
    echo
    gum confirm "Signed in to the ones you use?" || return 1
    remember apps
}

# ----------------------------------------------------------------------- list

run_step() {
    local name=$1 title=$2 ok=0
    clear
    heading "$title"
    # In a subshell, so Ctrl+C ends the step and not Setup.
    ("do_$name") || ok=1
    if ! is_done "$name"; then
        printf '\n%s is not done yet.' "$title"
        pause
    elif [ "$ok" = 1 ]; then # done before, and this time it was stopped
        printf '\n%s stays as it was.' "$title"
        pause
    fi
}

list() {
    local entry name title need about word row rows count start pick
    trap ':' INT
    while :; do
        rows=() count=0 start=""
        for entry in "${STEPS[@]}"; do
            IFS='|' read -r name title need about <<< "$entry"
            if is_done "$name"; then
                word=Done count=$((count + 1))
            else
                word="To do"
                [ "$need" = needed ] || word=Optional
            fi
            row=$(printf '%-13s %-10s %s' "$title" "$word" "$about")
            rows+=("$row|$name")
            # gum finds the row to start on by its text, not by its name.
            [ "$word" = Done ] || start=${start:-$row}
        done
        clear
        heading "Setup"
        echo "$count of ${#STEPS[@]} done. Up and Down move. Enter opens. Esc closes."
        echo
        pick=$(printf '%s\n' "${rows[@]}" "Close|close" \
            | gum choose --height 12 --header "" --label-delimiter "|" --selected "${start:-Close}") || pick=close
        [ "$pick" != close ] || break
        for entry in "${STEPS[@]}"; do
            IFS='|' read -r name title need about <<< "$entry"
            [ "$name" != "$pick" ] || run_step "$name" "$title"
        done
    done
    trap - INT
    clear
    if done_password && done_github; then return 0; fi
    # Esc counts as No in gum, so No must be the safe answer.
    if gum confirm --default=false "Password or GitHub is not done. Stop opening Setup at login?"; then
        mkdir -p "$state" && touch "$state/setup-quiet"
    else
        rm -f "$state/setup-quiet"
    fi
}

# One Setup window. A second call brings the first to the front.
open() {
    local id
    id=$(niri msg --json windows 2> /dev/null | jq -r --arg class "$class" 'first(.[] | select(.app_id == $class) | .id) // empty' || true)
    if [ -n "$id" ]; then
        niri msg action focus-window --id "$id"
    else
        setsid -f ghostty --class="$class" -e setup > /dev/null 2>&1 < /dev/null
    fi
}

case "${1:-}" in
    "") if [ -t 0 ] && [ -t 1 ]; then list; else open; fi ;;
    open) open ;;
    login)
        [ ! -e "$state/setup-quiet" ] || exit 0
        if done_password && done_github; then exit 0; fi
        # Noctalia writes the terminal colours at its first start. Wait for them,
        # but not for long: Setup matters more than its colours.
        for _ in $(seq 20); do
            [ ! -e "$HOME/.config/ghostty/themes/noctalia" ] || break
            sleep 1
        done
        open
        ;;
    browse) browse "${2:?address}" ;;
    status)
        for entry in "${STEPS[@]}"; do
            name=${entry%%|*}
            if is_done "$name"; then echo "$name done"; else echo "$name -"; fi
        done
        ;;
    *)
        if declare -F "do_$1" > /dev/null; then "do_$1"; else
            echo "setup [open | login | status | password | wifi | github | keys | fingerprint | files | backup | ai | apps]" >&2
            exit 2
        fi
        ;;
esac
