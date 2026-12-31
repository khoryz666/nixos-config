#!/usr/bin/env bash
# Every setting row in Desk (lib/settings.luau and open.luau) must have a case
# in bin/settings.sh, and every live value key must be emitted by `settings values`.
set -euo pipefail
cd "$(dirname "$0")/.."

settings_sh=bin/settings.sh
settings_lua=noctalia/plugins/desk/lib/settings.luau
open_lua=noctalia/plugins/desk/open.luau

{
    sed -nE 's/.*id = "([^"]+)".*/\1/p' "$settings_lua"
    sed -nE 's/.*"setting:([^"]+)".*/\1/p' "$open_lua"
} | sort -u | while read -r id; do
    grep -qE "^    ${id}\)" "$settings_sh" || { echo "Setting in Luau has no case in $settings_sh: $id" >&2; exit 1; }
done

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
keys=$(XDG_CONFIG_HOME="$work" bash "$settings_sh" values | jq -r 'keys[]')
sed -nE 's/.*value = "([^"]+)".*/\1/p' "$settings_lua" | sort -u | while read -r key; do
    grep -qxF "$key" <<< "$keys" || { echo "Value key in $settings_lua missing from settings values: $key" >&2; exit 1; }
done

echo "Every setting row and value matches bin/settings.sh."
