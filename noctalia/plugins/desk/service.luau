--!nonstrict
-- service: watches the system and publishes what it sees. No drawing.
--
-- INTENT
-- - One watcher, many readers. The bar and the panels only read
--   noctalia.state, so they can never disagree with each other.
-- - Speak only when the user can act: a save finished or failed, the backup
--   is old, an update is due. Each is said once, and the bar
--   keeps showing it after the notice is gone.
-- - Cheap: a small file read every two seconds, `git status` every ten.
--
-- STATE it publishes
--   status    `save status`, see bin/save.sh
--   progress  the running or last save, see write_progress in bin/save.sh
--   online    false when there is no network
--   focus     true when Focus mode (Do Not Disturb) is on
--   dark      true at night, when the desktop is dark
-- STATE it reads
--   refresh   set by a panel after a change, to look again now

local run = require("./lib/run.luau")

local progressPath = (noctalia.getenv("XDG_RUNTIME_DIR") or "/tmp") .. "/nixos-config/save.json"

local ticks = 0
-- Seed from any save.json already on disk at startup so pre-login saves do not
-- notify, while the very first save after boot always notifies.
local lastProgress = noctalia.readFile(progressPath) or ""
if lastProgress ~= "" then
  local existing = noctalia.json.decode(lastProgress)
  if existing ~= nil then
    noctalia.state.set("progress", existing)
  end
end
local toldUpdate = false
local toldBackup = {}

-- ------------------------------------------------------------------- the repo

local function readStatus()
  run.json({ "save", "status" }, function(status)
    if status == nil then
      return -- git is busy, for example during a save. The next look will do.
    end
    noctalia.state.set("status", status)

    -- Browser and kernel fixes arrive only with an update. `save auto` starts one
    -- after 7 days, so at 9 it found no good moment or failed.
    if (status.days or 0) >= 9 and not toldUpdate then
      toldUpdate = true
      noctalia.notify("Update is due", `The last one was {status.days} days ago. It starts by itself when the laptop is charging, online and has nothing unsaved.`, {
        actions = { { id = "open", label = "Update" } },
        onAction = "onNotice",
        context = "updates",
      })
    end
  end)
end

local function readOnline()
  run.json({ "sh", "-c", 'nmcli -t networking connectivity | grep -qx full && echo true || echo false' }, function(value)
    noctalia.state.set("online", value ~= false)
  end)
end

local function readFocus()
  run.json({ "sh", "-c", 'noctalia msg notification-dnd-status 2>/dev/null | grep -qx on && echo true || echo false' }, function(value)
    noctalia.state.set("focus", value == true)
  end)
end

-- Only the USB drive survives losing the laptop. A backup that fails says nothing
-- by itself, so its age is what is watched. Never set up is not nagged about.
local function readBackup()
  run.json({ "restore", "status" }, function(backup)
    if backup == nil then
      return
    end
    local function tell(title, last, days, drive)
      if toldBackup[title] or last == "" or days < 14 then
        return
      end
      toldBackup[title] = true
      noctalia.notify(title, `The last one was {days} days ago. Plug in {drive}.`, {
        actions = { { id = "open", label = "Backups" } },
        onAction = "onNotice",
        context = "backups",
      })
    end
    tell("Backup is old", backup.usb, backup.days, "the backup drive")
    tell("Phone backup is old", backup.phone, backup.phoneDays, "the phone and its drive")
  end)
end

local function readProgress()
  local raw = noctalia.readFile(progressPath)
  if raw == nil or raw == lastProgress then
    return
  end
  lastProgress = raw
  local progress = noctalia.json.decode(raw)
  if progress == nil then
    return
  end
  noctalia.state.set("progress", progress)
  if progress.state == "done" then
    noctalia.notify(progress.name, progress.pending and "Saved on this laptop. It goes to GitHub when you are online." or "Saved and running.")
    readStatus()
  elseif progress.state == "tried" then
    noctalia.notify("Running until you restart", "It is not saved yet. Press Win S to keep it.")
    readStatus()
  elseif progress.state ~= "running" then
    noctalia.notifyError(progress.title or "Not saved", progress.error, {
      actions = { { id = "open", label = "See why" } },
      onAction = "onNotice",
      context = "save",
    })
    readStatus()
  end
end

function onNotice(_, panelId)
  noctalia.togglePanel("hongye/desk:" .. panelId)
end

-- -------------------------------------------------------------------- running

noctalia.state.watch("refresh", function()
  readStatus()
end)

-- Sent by bin/save.sh or bin/settings.sh when state changes.
function onIpc()
  readProgress()
  readFocus()
end

noctalia.setUpdateInterval(2000)
function update()
  readProgress()
  noctalia.state.set("dark", noctalia.isDarkMode())
  if ticks % 5 == 0 then
    readStatus()
    readOnline()
    readFocus()
  end
  if ticks % 900 == 5 then -- after ten seconds, then every half hour
    readBackup()
    run.go({ "add-program", "index" }) -- does nothing when it is up to date
  end
  ticks += 1
end
