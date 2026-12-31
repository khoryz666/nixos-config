--!nonstrict
-- The settings, in one list for the Settings panel (Win+X) and Open (Win).
--
-- INTENT
-- - A setting is found in both places under the same name, or in neither.
-- - Each id is a case in bin/settings.sh. `value` is a key of `settings values`.
-- - `also` holds other words people type. They are searched and never shown.
-- - Five groups. If a sixth seems needed, first look for a row to remove.

local M = {}

M.groups = { "Connections", "Screen and sound", "Look", "Safety", "System" }

M.rows = {
  { id = "wifi", group = 1, name = "Wi-Fi", value = "wifi", also = "network internet wireless" },
  { id = "bluetooth", group = 1, name = "Bluetooth", value = "bluetooth", also = "headphones speaker" },
  { id = "phone", group = 1, name = "Phone", value = "phone", also = "android pair kde connect" },
  { id = "printers", group = 1, name = "Printers", also = "print scan" },
  { id = "disks", group = 1, name = "USB drives", also = "eject mount stick" },

  { id = "displays", group = 2, name = "Displays, until you log out", value = "displays", also = "monitor screen scale projector" },
  { id = "focus", group = 2, name = "Focus mode", value = "focus", also = "dnd do not disturb silence study read lock in", still = true },
  { id = "night", group = 2, name = "Night light", value = "night", also = "blue warm eyes", still = true },
  { id = "sound", group = 2, name = "Sound", value = "sound", also = "volume speaker microphone audio" },
  { id = "battery", group = 2, name = "Battery", value = "battery", also = "power mode performance saver" },

  { id = "mode", group = 3, name = "Day and night", value = "mode", also = "theme dark light auto appearance colour", still = true },
  { id = "look", group = 3, name = "Bar, colours and lock screen", also = "theme font desktop noctalia" },

  { id = "backups", group = 4, name = "Backups", also = "usb copy" },
  { id = "restore", group = 4, name = "Restore a file", also = "snapshot undelete recover" },
  { id = "phone-setup", group = 4, name = "Set up phone", also = "android pixel new apps" },
  { id = "phone-backup", group = 4, name = "Back up phone", also = "android usb copy" },
  { id = "phone-move", group = 4, name = "Move phone files", also = "android photos extract space hard drive" },
  { id = "password", group = 4, name = "Password", also = "login" },
  { id = "fingerprint", group = 4, name = "Fingerprint", value = "fingerprint", also = "finger touch" },

  { id = "updates", group = 5, name = "Updates", value = "updates", also = "upgrade version" },
  { id = "history", group = 5, name = "History", also = "undo go back saves rollback" },
  { id = "files", group = 5, name = "Open system files", also = "config nix nixos edit" },
  { id = "keys", group = 5, name = "Keys", hint = "Win /", also = "shortcuts keyboard" },
  { id = "setup", group = 5, name = "Setup", also = "welcome github sign in" },
  { id = "reset", group = 5, name = "Factory reset", also = "erase wipe start over" },
  { id = "about", group = 5, name = "About", value = "about", also = "version" },
}

return M
