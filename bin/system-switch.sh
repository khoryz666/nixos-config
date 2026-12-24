#!/usr/bin/env bash
# system-switch <switch|test> <built system>: the only part of a save that runs
# as root. Called by bin/save.sh through sudo or pkexec.
#
# INTENT
# - Small enough to read before approving. It never evaluates the repo as root,
#   so files in a home folder are never run as root through Nix.
# - Takes a finished system from the store and nothing else.
# - Does what nixos-rebuild does last: set the profile, so the boot menu gets an
#   entry, then activate in a unit of its own, so it survives if the desktop
#   that started it restarts.
# - Also keeps the boot menu to 5 systems. The weekly nix.gc frees their space.
set -euo pipefail

action=${1:-}
system=${2:-}
case "$action" in switch | test) ;; *) echo "switch or test?" >&2; exit 2 ;; esac
if ! [[ "$system" =~ ^/nix/store/[a-z0-9]{32}-nixos-system-[A-Za-z0-9._+-]+$ ]] \
    || [ ! -x "$system/bin/switch-to-configuration" ]; then
    echo "Not a built system: $system" >&2
    exit 2
fi

if [ "$action" = switch ]; then
    nix-env --profile /nix/var/nix/profiles/system --set "$system"
    # Keep the newest 5. Before activation, which rewrites the boot menu from what is left.
    nix-env --profile /nix/var/nix/profiles/system --delete-generations +5 \
        || echo "Could not remove old generations." >&2
fi
systemd-run -E LOCALE_ARCHIVE -E NIXOS_INSTALL_BOOTLOADER --collect --no-ask-password --pipe --quiet \
    --service-type=exec --unit=nixos-rebuild-switch-to-configuration --wait \
    "$system/bin/switch-to-configuration" "$action"
