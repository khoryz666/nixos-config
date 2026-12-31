#!/usr/bin/env bash
# Checks that day-night keeps mode, wallpaper, logo and OBS in lockstep, and
# that hook calls leave mode = "auto" alone.
set -euo pipefail
cd "$(dirname "$0")/.."

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
export XDG_CONFIG_HOME="$work/config"
export XDG_RUNTIME_DIR="$work/run"
mkdir -p "$XDG_RUNTIME_DIR" "$work/bin"
printf '#!/usr/bin/env bash\necho light\n' > "$work/bin/noctalia"
printf '#!/usr/bin/env bash\nexit 0\n' > "$work/bin/resvg"
printf '#!/usr/bin/env bash\nexit 0\n' > "$work/bin/busctl"
chmod +x "$work/bin/"*
export PATH="$work/bin:$PATH"

# Manual dark sets mode.toml, logo.toml (dark wallpaper + logo) and OBS dark.
bash bin/day-night.sh dark
grep -qx 'mode = "dark"' "$XDG_CONFIG_HOME/noctalia/mode.toml"
grep -qx 'path = "~/.local/share/wallpaper-dark.jpg"' "$XDG_CONFIG_HOME/noctalia/logo.toml"
grep -qx 'avatar_path = "~/nixos-config/logo/dark.svg"' "$XDG_CONFIG_HOME/noctalia/logo.toml"
grep -qx 'Theme=com.obsproject.Yami.Original' "$XDG_CONFIG_HOME/obs-studio/user.ini"

# Hook call updates logo/wallpaper/OBS without touching mode.toml.
DAY_NIGHT_HOOK=1 bash bin/day-night.sh light
grep -qx 'mode = "dark"' "$XDG_CONFIG_HOME/noctalia/mode.toml"
grep -qx 'path = "~/.local/share/wallpaper-light.jpg"' "$XDG_CONFIG_HOME/noctalia/logo.toml"
grep -qx 'Theme=com.obsproject.Yami.Light' "$XDG_CONFIG_HOME/obs-studio/user.ini"

# Auto removes mode.toml and syncs to Noctalia's resolved mode (stubbed as light).
bash bin/day-night.sh auto
[ ! -e "$XDG_CONFIG_HOME/noctalia/mode.toml" ]
grep -qx 'path = "~/.local/share/wallpaper-light.jpg"' "$XDG_CONFIG_HOME/noctalia/logo.toml"
grep -qx 'Theme=com.obsproject.Yami.Light' "$XDG_CONFIG_HOME/obs-studio/user.ini"

# Settings mode cycles auto -> light -> dark -> auto and reports live values.
printf '#!/usr/bin/env bash\nexec bash %q "$@"\n' "$PWD/bin/day-night.sh" > "$work/bin/day-night"
cat > "$work/bin/noctalia" <<'EOF'
#!/usr/bin/env bash
case "${2:-} ${3:-}" in
    "theme-mode-get ") echo light ;;
    "config-get nightlight.enabled") echo true ;;
    "notification-dnd-status ") echo on ;;
    *) exit 0 ;;
esac
EOF
chmod +x "$work/bin/day-night" "$work/bin/noctalia"

[ "$(bash bin/settings.sh values | jq -r '.mode')" = "Auto, light" ]
[ "$(bash bin/settings.sh values | jq -r '.night')" = "On" ]
[ "$(bash bin/settings.sh values | jq -r '.focus')" = "On" ]
bash bin/settings.sh mode
[ "$(bash bin/settings.sh values | jq -r '.mode')" = "Light" ]
bash bin/settings.sh mode
[ "$(bash bin/settings.sh values | jq -r '.mode')" = "Dark" ]
bash bin/settings.sh mode
[ "$(bash bin/settings.sh values | jq -r '.mode')" = "Auto, light" ]

echo "day-night keeps mode, wallpaper, logo, OBS and Settings in sync."
