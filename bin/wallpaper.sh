#!/usr/bin/env bash
# A random calm 4K wallpaper from wallhaven.cc at every login (niri starts it;
# Settings > New wallpaper runs it again). Last time's picture shows until the
# new one has downloaded; offline, it simply stays.
set -euo pipefail

dir="${XDG_CACHE_HOME:-$HOME/.cache}/wallpaper"
current="$dir/current"
mkdir -p "$dir"

# Swap pictures without a gap: start the new swaybg, then stop the old ones.
show() {
    local old
    mapfile -t old < <(pgrep -x swaybg || true)
    swaybg -m fill "$@" >/dev/null 2>&1 &
    sleep 1
    [ "${#old[@]}" -eq 0 ] || kill "${old[@]}" 2>/dev/null || true
}

if [ -s "$current" ]; then show -i "$current"; else show -c "#0f1419"; fi

# Calm topics only (busy scenes such as forests and flower fields came up with
# plain "landscape"); SFW, general category, at least 3840x2160, 16:9.
topics=(minimalism minimalism+landscape minimalism+mountains minimalism+sea fog+lake mist)
topic=${topics[RANDOM % ${#topics[@]}]}
api="https://wallhaven.cc/api/v1/search?categories=100&purity=100&atleast=3840x2160&ratios=16x9&sorting=random&q=$topic"

# Wi-Fi may still be connecting at login, so keep retrying for a few minutes.
url=$(curl -fsS --retry 12 --retry-all-errors --retry-delay 15 "$api" | jq -r '.data[0].path // empty') || exit 0
[ -n "$url" ] || exit 0
curl -fsS --retry 5 --retry-all-errors --max-filesize 60M -o "$dir/next" "$url" || exit 0
mv "$dir/next" "$current"
show -i "$current"
