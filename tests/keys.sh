#!/usr/bin/env bash
# Every Win key that the help teaches must be bound in niri/config.kdl. The help is
# written by hand in several places, so a changed key would go on being taught.
set -euo pipefail
cd "$(dirname "$0")/.."

desk=noctalia/plugins/desk
{
    grep -ohE '"Win [^"]+"' $desk/keys.luau $desk/hints.luau | tr -d '"'
    sed -n "/<< 'KEYS'/,/^KEYS/p" bin/setup.sh | grep -oE '^Win [A-Za-z]+  ' | sed 's, *$,,'
    grep -oE '<kbd>Win</kbd>( <kbd>[^<]+</kbd>)+' site/*.html -h | sed 's/<[^>]*>//g'
} | sort -u | while read -r keys; do
    bind=${keys// /+}
    bind=${bind/%\//Slash}
    grep -qF "    $bind " niri/config.kdl || { echo "Taught but not bound: $keys" >&2; exit 1; }
done
echo "Every taught key is bound."
