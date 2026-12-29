#!/usr/bin/env bash
# Plugs fake USB drives into Noctalia's USB plugin, as pkgs/usb-manager.patch
# leaves it, and checks what it mounts and opens.
#
# INTENT
# - The plugin moves with Settings > Updates. A patch that still applies does not
#   prove that a drive still opens.
set -euo pipefail
cd "$(dirname "$0")/.."

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
plugin=$(nix eval --raw --inputs-from . --impure --expr '(builtins.getFlake (toString ./.)).inputs.noctalia-plugins.outPath')/usb-manager
cp --no-preserve=mode -r "$plugin" "$work"
patch -s -d "$work" -p1 < pkgs/usb-manager.patch

{
    cat << 'LUAU'
local files, dirs, ran, cfg = {}, {}, {}, { auto_mount = true, open_after_mount = true, file_manager = "FM" }
noctalia = {
  readFile = function(p) return files[p] end,
  fileExists = function(p) return files[p] ~= nil end,
  fileInfo = function(p) return files[p] and { mtime = #files[p] } or nil end,
  listDir = function(p) return dirs[p] and table.clone(dirs[p]) or nil end,
  getConfig = function(k) return cfg[k] end,
  tr = function(k) return k end, notify = function() end, notifyError = function(_, b) table.insert(ran, "ERR " .. tostring(b)) end,
  string = { trim = function(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end },
  json = { encode = function() return tostring(math.random()) end, decode = function() end },
  state = { set = function() end, get = function() end, watch = function() end },
  diskStats = function() end, setUpdateInterval = function() end, nowMs = function() return 1 end, getenv = function() end, log = function() end,
  runAsync = function(a, cb)
    local s = type(a) == "table" and table.concat(a, " ") or a
    table.insert(ran, s)
    if cb and s:find("udisksctl mount") then cb({ exitCode = 0, stdout = "Mounted /dev/sda1 at /run/media/u/MY STICK\n", stderr = "" }) end
    return true
  end,
}
local function stick(label, ready)
  dirs["/sys/block"] = { "sda" }; dirs["/sys/block/sda"] = { "sda1" }
  files["/sys/block/sda/dev"] = "8:0"; files["/sys/block/sda/size"] = "1000"; files["/sys/block/sda/removable"] = "1"
  files["/sys/block/sda/diskseq"] = label
  files["/sys/block/sda/sda1/partition"] = "1"; files["/sys/block/sda/sda1/dev"] = "8:1"; files["/sys/block/sda/sda1/size"] = "900"
  files["/run/udev/data/b8:0"] = "E:ID_BUS=usb\n"
  files["/run/udev/data/b8:1"] = ready and `E:ID_FS_TYPE=ext4\nE:ID_FS_USAGE=filesystem\nE:ID_FS_LABEL={label}\n` or nil
end
local function gone() dirs["/sys/block"] = {} ; update() end
local function expect(name, want)
  local got = table.concat(ran, " | "); ran = {}
  assert(got == want, `{name}: "{got}", not "{want}"`)
end
local MOUNT = "udisksctl mount -b /dev/sda1 | FM '/run/media/u/MY STICK'"
LUAU
    cat "$work/usb-manager/service.luau"
    cat << 'LUAU'
stick("old", true); update(); expect("in before login", "")
gone(); stick("a", true); update(); update(); expect("a stick", MOUNT)
gone(); stick("b", false); update(); expect("partition not read yet", "")
stick("b", true); update(); update(); expect("partition read", MOUNT)
gone(); stick("backup", true); update(); update(); expect("the backup drive", "settings backups")
gone(); stick("phone", true); update(); expect("the phone drive", "settings backups")
stick("phone", false); update(); stick("phone", true); update(); expect("formatted while in", "")
LUAU
} > "$work/test.luau"
nix shell --inputs-from . nixpkgs#luau -c luau "$work/test.luau"
echo "USB drives open when plugged in."
