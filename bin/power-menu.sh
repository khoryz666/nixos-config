#!/usr/bin/env bash
# Lock, suspend, log out, restart or shut down, picked in fuzzel.
# Bound to Ctrl+Alt+Delete in niri and to the power button in waybar.
set -euo pipefail

choice=$(printf '%s\n' Lock Suspend "Log out" Restart "Shut down" | fuzzel --dmenu --prompt "power: " --lines 5) || exit 0
case "$choice" in
    Lock) swaylock -f ;;
    Suspend) systemctl suspend ;;
    "Log out") niri msg action quit --skip-confirmation ;;
    Restart) systemctl reboot ;;
    "Shut down") systemctl poweroff ;;
esac
