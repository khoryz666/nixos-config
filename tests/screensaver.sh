#!/usr/bin/env bash
# Checks screensaver start, resume, blank cover handoff, wake lock, and stop.
set -euo pipefail
cd "$(dirname "$0")/.."

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
export XDG_RUNTIME_DIR="$work/run"
mkdir -p "$XDG_RUNTIME_DIR" "$work/bin"

log="$work/calls.log"
: > "$log"

cat > "$work/bin/noctalia" <<'EOF'
#!/usr/bin/env bash
if [ "${1:-}" = "msg" ] && [ "${2:-}" = "status" ]; then
    printf '{"locked": %s}\n' "${FAKE_LOCKED:-false}"
else
    echo "noctalia:$*" >> "$FAKE_LOG"
fi
EOF
cat > "$work/bin/niri" <<'EOF'
#!/usr/bin/env bash
if [ "${1:-}" = "msg" ] && [ "${2:-}" = "--json" ] && [ "${3:-}" = "windows" ]; then
    printf '%s\n' "${FAKE_WINDOWS:-[]}"
elif [ "${1:-}" = "msg" ] && [ "${2:-}" = "action" ] && [ "${3:-}" = "close-window" ]; then
    echo "close:$*" >> "$FAKE_LOG"
fi
EOF
cat > "$work/bin/ghostty" <<'EOF'
#!/usr/bin/env bash
echo "ghostty:$*" >> "$FAKE_LOG"
EOF
chmod +x "$work/bin/"*
export PATH="$work/bin:$PATH"
export FAKE_LOG="$log"

# Skips while the session is locked.
FAKE_LOCKED=true bash bin/screensaver.sh start
[ ! -s "$log" ]

# Starts fullscreen Ghostty with expected flags when unlocked.
FAKE_LOCKED=false bash bin/screensaver.sh start
sleep 0.1
grep -q -- '--class=hongye.screensaver' "$log"
grep -q -- '--fullscreen=true' "$log"
grep -q -- '--confirm-close-surface=false' "$log"
grep -q -- '--notify-on-command-finish=never' "$log"

# Does not start a second window when one already exists in niri.
lines_before=$(wc -l < "$log")
FAKE_WINDOWS='[{"id":42,"app_id":"hongye.screensaver"}]' bash bin/screensaver.sh start
sleep 0.1
[ "$(wc -l < "$log")" -eq "$lines_before" ]

# Resume before blank stops the screensaver without locking.
: > "$log"
FAKE_WINDOWS='[{"id":42,"app_id":"hongye.screensaver"}]' bash bin/screensaver.sh resume
grep -q -- 'close:msg action close-window --id 42' "$log"
if grep -q -- 'session lock' "$log"; then echo "unexpected lock on resume" >&2; exit 1; fi

# Blank marks blanked, powers monitors off, and keeps the cover window open.
: > "$log"
FAKE_WINDOWS='[{"id":42,"app_id":"hongye.screensaver"}]' bash bin/screensaver.sh blank
[ -e "$XDG_RUNTIME_DIR/screensaver.blanked" ]
[ "$(sed -n '1p' "$log")" = "noctalia:msg dpms-off" ]
if grep -q -- 'close-window' "$log"; then echo "unexpected close-window on blank" >&2; exit 1; fi

# Resume after blank leaves the black cover intact for wake.
: > "$log"
FAKE_WINDOWS='[{"id":42,"app_id":"hongye.screensaver"}]' bash bin/screensaver.sh resume
[ ! -s "$log" ]

# Wake locks first, powers monitors on, then closes the black cover and clears state.
: > "$log"
FAKE_LOCKED=true FAKE_WINDOWS='[{"id":42,"app_id":"hongye.screensaver"}]' bash bin/screensaver.sh wake
[ "$(sed -n '1p' "$log")" = "noctalia:msg session lock" ]
[ "$(sed -n '2p' "$log")" = "noctalia:msg dpms-on" ]
[ "$(sed -n '3p' "$log")" = "close:msg action close-window --id 42" ]
[ ! -e "$XDG_RUNTIME_DIR/screensaver.blanked" ]

echo "screensaver checks passed."
