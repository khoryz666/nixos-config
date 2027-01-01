#!/usr/bin/env bash
# screensaver [start|stop|resume|blank|wake|run]: fullscreen sumi-e horizon
# shader in Ghostty, using the active Hongye day or night palette. Started by
# Noctalia after 3 min idle, turned into a pure-black cover + DPMS off at 5 min,
# and locked on wake without flashing the desktop.
set -euo pipefail

runtime="${XDG_RUNTIME_DIR:-/tmp}"
pidfile="$runtime/screensaver.pid"
blankfile="$runtime/screensaver.blanked"
lockfile="$runtime/screensaver.lock"
app_id="hongye.screensaver"

run_child=""
run_blanked=0

is_locked() {
    command -v noctalia >/dev/null 2>&1 \
        && noctalia msg status 2>/dev/null | jq -e '.locked == true' >/dev/null 2>&1
}

running_pid() {
    local pid cmdline
    [ -r "$pidfile" ] || return 1
    pid=$(cat "$pidfile" 2>/dev/null || true)
    [[ "$pid" =~ ^[0-9]+$ ]] || return 1
    kill -0 "$pid" 2>/dev/null || return 1
    cmdline=$(tr '\0' ' ' < "/proc/$pid/cmdline" 2>/dev/null || true)
    case "$cmdline" in
        *screensaver*) printf '%s\n' "$pid" ;;
        *) return 1 ;;
    esac
}

window_ids() {
    command -v niri >/dev/null 2>&1 || return 0
    niri msg --json windows 2>/dev/null \
        | jq -r --arg id "$app_id" '.[] | select(.app_id == $id) | .id' 2>/dev/null || true
}

shader_path() {
    local candidate="${XDG_CONFIG_HOME:-$HOME/.config}/ghostty/screensaver.glsl"
    if [ -r "$candidate" ]; then
        printf '%s\n' "$candidate"
        return
    fi
    candidate="$(cd "$(dirname "$0")/.." && pwd)/ghostty/screensaver.glsl"
    if [ -r "$candidate" ]; then
        printf '%s\n' "$candidate"
    fi
}

start() {
    local shader
    local -a shader_args=()
    exec 9> "$lockfile"
    flock -n 9 || exit 0
    # Never start over the lock screen.
    if is_locked; then
        exit 0
    fi
    rm -f "$blankfile"
    if running_pid >/dev/null || [ -n "$(window_ids)" ]; then
        exit 0
    fi
    shader=$(shader_path)
    if [ -n "$shader" ]; then
        shader_args=(--custom-shader="$shader" --custom-shader-animation=true)
    fi
    setsid -f ghostty \
        --class="$app_id" \
        --gtk-single-instance=false \
        --fullscreen=true \
        --confirm-close-surface=false \
        --notify-on-command-finish=never \
        --scrollbar=never \
        --window-decoration=false \
        --window-padding-x=0 \
        --window-padding-y=0 \
        --background-opacity=1 \
        --quit-after-last-window-closed=true \
        "${shader_args[@]}" \
        -e "$0" run < /dev/null > /dev/null 2>&1 9>&-
}

run() {
    printf '%s\n' "$$" > "$pidfile"
    trap 'run_blanked=1; [ -n "$run_child" ] && kill "$run_child" 2>/dev/null || true' USR1
    trap '[ -n "$run_child" ] && kill "$run_child" 2>/dev/null || true; rm -f "$pidfile"; exit 0' TERM INT HUP

    # Hide cursor, pause briefly so manual launch from Open does not exit on
    # initial pointer motion, flush buffered input, then enable any-event mouse
    # tracking so moving the mouse or pressing any key exits cleanly.
    printf '\033[?25l\033[2J\033[H'
    sleep 0.3 &
    run_child=$!
    wait "$run_child" || true
    run_child=""

    if [ "$run_blanked" -eq 0 ]; then
        while read -r -t 0.01 -n 1 _; do :; done
        stty -echo -icanon min 1 time 0 2>/dev/null || true
        printf '\033[?1003h'
        dd bs=1 count=1 status=none <&0 >/dev/null 2>&1 &
        run_child=$!
        wait "$run_child" || true
        wait "$run_child" 2>/dev/null || true
        run_child=""
    fi

    if [ "$run_blanked" -eq 1 ]; then
        # Disable mouse reporting and clear the terminal to #000000 so the
        # shader outputs pure black while holding the cover until wake locks.
        printf '\033[?1003l\033[?25l\033]11;#000000\007\033[48;2;0;0;0m\033[2J\033[H'
        while :; do
            sleep 60 &
            run_child=$!
            wait "$run_child" || true
        done
    fi

    trap - USR1 TERM INT HUP
    rm -f "$pidfile"
}

stop() {
    local pid id
    if pid=$(running_pid); then
        kill "$pid" 2>/dev/null || true
    fi
    rm -f "$pidfile" "$blankfile"
    while IFS= read -r id; do
        [ -n "$id" ] || continue
        niri msg action close-window --id "$id" >/dev/null 2>&1 || true
    done < <(window_ids)
}

resume() {
    # If already transitioned to blank, keep the pure-black cover up until wake locks.
    [ ! -e "$blankfile" ] || exit 0
    stop
}

blank() {
    local pid
    if ! is_locked; then
        touch "$blankfile"
        if pid=$(running_pid); then
            kill -USR1 "$pid" 2>/dev/null || true
            sleep 0.05
        fi
    fi
    noctalia msg dpms-off >/dev/null 2>&1 \
        || niri msg action power-off-monitors >/dev/null 2>&1 || true
}

wake() {
    local i
    noctalia msg session lock >/dev/null 2>&1 || true
    noctalia msg dpms-on >/dev/null 2>&1 || true
    # Hold the pure-black cover until Noctalia reports locked (up to 2 s), so
    # waking never flashes the desktop while never trapping the user if lock fails.
    if command -v noctalia >/dev/null 2>&1; then
        for ((i = 0; i < 20; i++)); do
            is_locked && break
            sleep 0.1
        done
    fi
    stop
}

case "${1:-start}" in
    start) start ;;
    stop) stop ;;
    resume) resume ;;
    blank) blank ;;
    wake) wake ;;
    run) run ;;
    *) echo "screensaver [start|stop|resume|blank|wake]" >&2; exit 2 ;;
esac
