#!/usr/bin/env bash
# Random calm 4K wallpapers from wallhaven.cc. Keeps the last 5 downloads in
# ~/.cache/wallpaper; each run (every login, and Settings > New wallpaper)
# shows a random cached one at once, then downloads one new picture and drops
# the oldest. Only the very first login waits for a download.
set -euo pipefail

keep=5
dir="${XDG_CACHE_HOME:-$HOME/.cache}/wallpaper"
mkdir -p "$dir"
rm -f "$dir/current" "$dir/next" # files from the one-picture version

# Swap pictures without a gap: start the new swaybg, then stop the old ones.
show() {
    local old
    mapfile -t old < <(pgrep -x swaybg || true)
    swaybg -m fill "$@" >/dev/null 2>&1 &
    sleep 1
    [ "${#old[@]}" -eq 0 ] || kill "${old[@]}" 2>/dev/null || true
}

# Cached pictures, oldest first.
cached() { find "$dir" -maxdepth 1 -type f -name 'wallhaven-*' -printf '%T@ %p\n' | sort -n | cut -d' ' -f2-; }

# Show a random cached picture other than the last one shown.
show_random() {
    local last pick=() f
    last=$(cat "$dir/shown" 2>/dev/null || true)
    mapfile -t pick < <(cached)
    [ "${#pick[@]}" -gt 0 ] || return 1
    if [ "${#pick[@]}" -gt 1 ]; then
        for i in "${!pick[@]}"; do [ "${pick[$i]}" != "$last" ] || unset 'pick[i]'; done
        pick=("${pick[@]}")
    fi
    f=${pick[RANDOM % ${#pick[@]}]}
    echo "$f" > "$dir/shown"
    show -i "$f"
}

# Download one new picture into the cache. Calm topics only (plain
# "landscape" brought forests and flower fields); SFW, at least 3840x2160, 16:9.
fetch() {
    local topics=(minimalism minimalism+landscape minimalism+mountains minimalism+sea fog+lake mist)
    local topic=${topics[RANDOM % ${#topics[@]}]} url file
    # Wi-Fi may still be connecting at login, so keep retrying for a few minutes.
    url=$(curl -fsS --retry 12 --retry-all-errors --retry-delay 15 \
        "https://wallhaven.cc/api/v1/search?categories=100&purity=100&atleast=3840x2160&ratios=16x9&sorting=random&q=$topic" \
        | jq -r '.data[0].path // empty') || return 1
    [ -n "$url" ] || return 1
    file="$dir/${url##*/}"
    [ -e "$file" ] && return 0
    curl -fsS --retry 5 --retry-all-errors --max-filesize 60M -o "$file.part" "$url" || { rm -f "$file.part"; return 1; }
    mv "$file.part" "$file"
}

if ! show_random; then
    # First login: plain background until the first picture arrives.
    show -c "#0f1419"
    fetch || exit 0
    show_random
fi

# One new picture per run keeps the set changing; on first login, fill the cache.
mapfile -t have < <(cached)
need=$((keep - ${#have[@]})); [ "$need" -ge 1 ] || need=1
for _ in $(seq "$need"); do fetch || break; done

# Drop the oldest pictures beyond $keep, but never the one on screen.
shown=$(cat "$dir/shown" 2>/dev/null || true)
mapfile -t have < <(cached)
extra=$((${#have[@]} - keep))
for f in "${have[@]}"; do
    [ "$extra" -gt 0 ] || break
    [ "$f" != "$shown" ] || continue
    rm -f "$f"
    extra=$((extra - 1))
done
